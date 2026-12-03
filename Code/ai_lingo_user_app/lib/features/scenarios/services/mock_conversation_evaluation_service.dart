import '../models/conversation_models.dart';
import '../models/scenario_models.dart';
import 'conversation_evaluation_service.dart';
import 'evaluation_spelling_support.dart';

/// Rule-based practice evaluator (not a linguistic LLM).
///
/// Categories are scored independently. Politeness/style suggestions never
/// reduce the Grammar score. Overall uses only available category scores.
class MockConversationEvaluationService
    implements ConversationEvaluationService {
  MockConversationEvaluationService({
    this.latency = const Duration(milliseconds: 900),
  });

  final Duration latency;

  /// Grammar: at least one inspectable sentence (~5+ words) or 8+ total words.
  static const int grammarMinWords = 8;
  static const int grammarMinSentenceWords = 5;

  /// Vocabulary: at least 3 distinct-ish content-word tokens across user turns.
  /// (Short but real answers like "customer support experience" must qualify.)
  static const int vocabularyMinContentWords = 3;

  /// Conversation: one on-topic hit, or two meaningful practice turns.
  static const int conversationMinTurns = 2;
  static const int conversationMinWordsMultiTurn = 8;
  static const int conversationMinTopicalWords = 3;

  /// Overall requires at least this many scored categories.
  static const int overallMinAvailableCategories = 2;

  @override
  Future<ConversationEvaluation> evaluate({
    required ScenarioItem scenario,
    required ScenarioConversationProfile profile,
    required String levelLabel,
    required List<ConversationMessage> messages,
    String? levelCode,
  }) async {
    await Future<void>.delayed(latency);

    final resolvedLevelCode = resolveLevelCode(levelCode, levelLabel);
    final scenarioKey = _scenarioKey(scenario, profile);
    final allUserTurns = messages.where((m) => m.isUser).toList();
    if (allUserTurns.isEmpty) {
      throw StateError('Cannot evaluate a conversation without user messages.');
    }

    // Gibberish / empty noise never contributes to scoring evidence.
    final userMessages = meaningfulUserMessages(messages);
    if (userMessages.isEmpty) {
      return _insufficientResult(
        scenario: scenario,
        profile: profile,
        levelLabel: levelLabel,
        levelCode: resolvedLevelCode,
        reason:
            'Your replies did not contain enough clear English to score yet. '
            'Try a full sentence related to the scenario.',
        analyzedMessageIds: messages.map((m) => m.id).toList(),
      );
    }

    final practiceMessages = practiceUserMessages(
      userMessages,
      scenarioKey: scenarioKey,
    );
    final practiceWords = countWords(practiceMessages);
    final weakTurnCount = allUserTurns
        .where(
          (m) =>
              !isShortNumericAnswer(m.text) &&
              (isGibberish(m.text) ||
                  isGreetingOnly(m.text, scenarioKey: scenarioKey)),
        )
        .length;
    final aiMisunderstandCount = countAiMisunderstandings(
      messages,
      scenarioKey: scenarioKey,
    );
    final findings = _collectFindings(
      userMessages: practiceMessages.isNotEmpty ? practiceMessages : userMessages,
      levelCode: resolvedLevelCode,
      scenarioKey: scenarioKey,
    );
    final grammarFindings = findings
        .where(
          (f) =>
              f.kind == EvaluationFindingKind.grammar ||
              f.kind == EvaluationFindingKind.spelling,
        )
        .toList();
    final vocabularyFindings = findings
        .where((f) => f.kind == EvaluationFindingKind.vocabulary)
        .toList();
    final styleFindings =
        findings.where((f) => f.kind == EvaluationFindingKind.style).toList();

    final scoringPool =
        practiceMessages.isNotEmpty ? practiceMessages : userMessages;
    final canScoreGrammar = _hasGrammarEvidence(scoringPool, practiceWords);
    final canScoreVocabulary = _hasVocabularyEvidence(
      scoringPool,
      scenarioKey: scenarioKey,
    );
    final canScoreConversation =
        _hasConversationEvidence(scoringPool, scenarioKey);

    final evidenceCeiling = _evidenceCeiling(
      practiceTurns: practiceMessages.length,
      practiceWords: practiceWords,
      weakTurnCount: weakTurnCount,
      totalUserTurns: allUserTurns.length,
    );

    final grammarScore = canScoreGrammar
        ? _scoreGrammar(
            grammarFindings.length,
            resolvedLevelCode,
            evidenceCeiling: evidenceCeiling,
          )
        : null;
    final vocabularyScore = canScoreVocabulary
        ? _scoreVocabulary(
            vocabularyFindings.length,
            scoringPool,
            resolvedLevelCode,
            evidenceCeiling: evidenceCeiling,
          )
        : null;
    final conversationScore = canScoreConversation
        ? _scoreConversation(
            scoringPool,
            resolvedLevelCode,
            scenarioKey,
            weakTurnCount: weakTurnCount,
            totalUserTurns: allUserTurns.length,
            evidenceCeiling: evidenceCeiling,
            aiMisunderstandCount: aiMisunderstandCount,
          )
        : null;

    final categoryScores = [
      CategoryScore(label: 'Grammar', score: grammarScore),
      CategoryScore(label: 'Vocabulary', score: vocabularyScore),
      CategoryScore(label: 'Conversation', score: conversationScore),
    ];
    final available = categoryScores.where((c) => c.isAvailable).toList();
    final status = _statusFor(available.length);

    final overall = available.length >= overallMinAvailableCategories
        ? (available.map((c) => c.score!).reduce((a, b) => a + b) /
                available.length)
            .round()
        : null;

    final displayFindings = <GrammarCorrection>[
      ...grammarFindings,
      ...vocabularyFindings,
      if (_includeStyleSuggestions(resolvedLevelCode)) ...styleFindings,
    ];

    final strengths = _strengthsSummary(
      scenarioKey: scenarioKey,
      levelCode: resolvedLevelCode,
      userMessages: userMessages,
      grammarScore: grammarScore,
      vocabularyScore: vocabularyScore,
      conversationScore: conversationScore,
      grammarFindings: grammarFindings,
    );

    return ConversationEvaluation(
      overallScore: overall,
      overallSummary: _overallSummary(
        status: status,
        overall: overall,
        levelCode: resolvedLevelCode,
        available: available,
        canScoreGrammar: canScoreGrammar,
        canScoreVocabulary: canScoreVocabulary,
        canScoreConversation: canScoreConversation,
      ),
      categoryScores: categoryScores,
      corrections: displayFindings,
      coachFeedback: _coachFeedback(
        status: status,
        scenarioKey: scenarioKey,
        categoryLabel: profile.categoryLabel,
        resolvedLevelCode: resolvedLevelCode,
        userMessages: userMessages,
        grammarCount: grammarFindings.length,
        vocabCount: vocabularyFindings.length,
        styleCount: styleFindings.length,
        grammarScore: grammarScore,
        vocabularyScore: vocabularyScore,
        conversationScore: conversationScore,
        aiMisunderstandCount: aiMisunderstandCount,
      ),
      suggestedPhrases: _practiceSuggestions(
        scenarioKey: scenarioKey,
        profile: profile,
        userMessages: userMessages,
        findings: displayFindings,
      ),
      isMockEvaluation: true,
      scenario: scenario,
      levelLabel: levelLabel,
      categoryLabel: profile.categoryLabel,
      levelCode: resolvedLevelCode,
      hasSufficientEvidence: status != EvaluationStatus.insufficientData,
      status: status,
      strengthsSummary: displayFindings.isEmpty ? strengths : null,
      analyzedMessageIds: messages.map((m) => m.id).toList(),
    );
  }

  static EvaluationStatus _statusFor(int availableCount) {
    if (availableCount <= 0) return EvaluationStatus.insufficientData;
    if (availableCount >= 3) return EvaluationStatus.evaluated;
    return EvaluationStatus.partial;
  }

  static bool _hasGrammarEvidence(
    List<ConversationMessage> userMessages,
    int totalWords,
  ) {
    if (totalWords >= grammarMinWords) return true;
    return userMessages.any((m) {
      final words = m.text
          .trim()
          .split(RegExp(r'\s+'))
          .where((w) => w.isNotEmpty)
          .length;
      return words >= grammarMinSentenceWords &&
          RegExp(
            r'\b(i|you|we|they|he|she|it|am|is|are|was|were|have|has|had|'
            r'do|does|did|will|would|can|could|want|like|need|work|go|went)\b',
            caseSensitive: false,
          ).hasMatch(m.text);
    });
  }

  static bool _hasVocabularyEvidence(
    List<ConversationMessage> userMessages, {
    String? scenarioKey,
  }) {
    final count = _contentWordCount(userMessages);
    if (count >= vocabularyMinContentWords) return true;
    // Short topical answers (e.g. "software developer") still carry vocab evidence.
    if (count >= 2 && scenarioKey != null) {
      final joined =
          userMessages.map((m) => m.text.toLowerCase()).join(' ');
      if (_topicPattern(scenarioKey).hasMatch(joined)) return true;
    }
    // Restaurant booking fragments: "4 people", "tomorrow at 8 pm".
    if (scenarioKey != null &&
        _hasRestaurantBookingEvidence(userMessages, scenarioKey)) {
      return true;
    }
    return false;
  }

  static bool _hasConversationEvidence(
    List<ConversationMessage> userMessages,
    String scenarioKey,
  ) {
    final pattern = _topicPattern(scenarioKey);
    final minTopicalWords = _minTopicalWordsFor(scenarioKey);
    // Short but on-topic replies (e.g. interview answers) still count.
    final topical = userMessages.any((m) {
      final words = m.text
          .trim()
          .split(RegExp(r'\s+'))
          .where((w) => w.isNotEmpty)
          .length;
      final normalized =
          EvaluationSpellingSupport.normalizeForTopic(m.text, scenarioKey);
      return words >= minTopicalWords && pattern.hasMatch(normalized);
    });
    if (topical) return true;
    if (_hasRestaurantBookingEvidence(userMessages, scenarioKey)) {
      return true;
    }
    // Multiple turns only count when there is enough language to judge continuity.
    return userMessages.length >= conversationMinTurns &&
        countWords(userMessages) >= conversationMinWordsMultiTurn;
  }

  /// Party size / date / clock replies are real restaurant practice turns.
  static bool _hasRestaurantBookingEvidence(
    List<ConversationMessage> userMessages,
    String scenarioKey,
  ) {
    if (!scenarioKey.toLowerCase().contains('restaurant')) return false;
    final joined = userMessages
        .map(
          (m) => EvaluationSpellingSupport.normalizeForTopic(
            m.text,
            scenarioKey,
          ),
        )
        .join(' ');
    if (userMessages.any((m) => isShortNumericAnswer(m.text))) return true;
    if (RegExp(
      r'\b\d{1,2}\s*(people|guests|persons?|of us)\b',
    ).hasMatch(joined)) {
      return true;
    }
    if (RegExp(
      r'\b(today|tonight|tomorrow|this evening)\b',
    ).hasMatch(joined)) {
      return true;
    }
    if (RegExp(
      r'\b\d{1,2}(?::\d{2})?\s*(am|pm|a\.m\.|p\.m\.)\b',
    ).hasMatch(joined)) {
      return true;
    }
    return false;
  }

  static int _minTopicalWordsFor(String scenarioKey) {
    final key = scenarioKey.toLowerCase();
    // Interview / social / restaurant booking answers are often short.
    if (key.contains('job') ||
        key.contains('interview') ||
        key.contains('career') ||
        key.contains('meeting') ||
        key.contains('people') ||
        key.contains('daily') ||
        key.contains('restaurant')) {
      return 2;
    }
    return conversationMinTopicalWords;
  }

  static int _contentWordCount(List<ConversationMessage> userMessages) {
    const stop = {
      'a',
      'an',
      'the',
      'and',
      'or',
      'but',
      'to',
      'of',
      'in',
      'on',
      'for',
      'with',
      'at',
      'is',
      'am',
      'are',
      'was',
      'were',
      'be',
      'been',
      'i',
      'you',
      'we',
      'they',
      'he',
      'she',
      'it',
      'my',
      'your',
      'me',
      'please',
      'yes',
      'no',
      'ok',
      'okay',
      'hi',
      'hello',
      'thanks',
      'thank',
    };
    return userMessages
        .expand((m) => m.text.toLowerCase().split(RegExp(r'[^a-z]+')))
        .where((w) => w.length > 2 && !stop.contains(w))
        .length;
  }

  static String _scenarioKey(
    ScenarioItem scenario,
    ScenarioConversationProfile profile,
  ) {
    final fromProfile = profile.scenarioKey.trim().toLowerCase();
    if (fromProfile.isNotEmpty) return fromProfile;
    return scenario.title.trim().toLowerCase();
  }

  static RegExp _topicPattern(String scenarioKey) {
    final key = scenarioKey.toLowerCase();
    if (key.contains('restaurant')) {
      return RegExp(
        r'\b(table|book\w*|reservation\w*|menu|order\w*|food\w*|drink\w*|'
        r'bill|dish\w*|allerg\w*|vegetarian|vegan|water|recommend\w*|'
        r'meat|beef|chicken|lamb|fish|seafood|eat\w*|prefer\w*|pizza|pasta|'
        r'waiter|seat\w*|people|guests|persons?|tomorrow|tonight|today|'
        r'evening|morning|pm|am)\b',
      );
    }
    if (key.contains('job') ||
        key.contains('interview') ||
        key.contains('career')) {
      // Use stem prefixes so "skills", "developer", "responsibilities" match.
      return RegExp(
        r'\b(experience\w*|skill\w*|role\w*|team\w*|work\w*|job\w*|'
        r'responsib\w*|project\w*|compan\w*|interview\w*|qualif\w*|'
        r'previous|develop\w*|software|engineer\w*|manager\w*|career\w*|'
        r'strength\w*|weakness\w*|achieve\w*|position\w*|employ\w*|hire\w*)\b',
      );
    }
    if (key.contains('travel')) {
      return RegExp(
        r'\b(hotel\w*|room\w*|check.?in|check.?out|flight\w*|train\w*|bus|'
        r'metro|map\w*|direction\w*|luggage|breakfast|airport|ticket\w*|'
        r'travel\w*|trip\w*|station\w*)\b',
      );
    }
    if (key.contains('shop')) {
      return RegExp(
        r'\b(size\w*|price\w*|cost\w*|color|colour|pay\w*|card|return\w*|'
        r'fit\w*|try.?on|discount\w*|stock|item\w*|buy\w*|shop\w*|receipt)\b',
      );
    }
    if (key.contains('daily')) {
      return RegExp(
        r'\b(week\w*|weekend|day\w*|coffee|relax\w*|busy|family|friend\w*|'
        r'how are|how was|tonight|morning|evening|weather|plan\w*)\b',
      );
    }
    if (key.contains('meeting') ||
        key.contains('people') ||
        key.contains('social')) {
      return RegExp(
        r'\b(meet\w*|name|nice to|interest\w*|hobb\w*|free time|work\w*|'
        r'live\w*|from|linkedin|introduce\w*|pleasure|friend\w*)\b',
      );
    }
    return RegExp(r'\b(please|thank\w*|yes|hello|help\w*)\b');
  }

  ConversationEvaluation _insufficientResult({
    required ScenarioItem scenario,
    required ScenarioConversationProfile profile,
    required String levelLabel,
    required String levelCode,
    required String reason,
    List<String> analyzedMessageIds = const [],
  }) {
    return ConversationEvaluation(
      overallScore: null,
      overallSummary: reason,
      categoryScores: const [
        CategoryScore(label: 'Grammar'),
        CategoryScore(label: 'Vocabulary'),
        CategoryScore(label: 'Conversation'),
      ],
      corrections: const [],
      coachFeedback:
          'This is not a low score — there was not enough clear English yet '
          'to judge categories at $levelCode. $reason',
      suggestedPhrases: _practiceSuggestions(
        scenarioKey: _scenarioKey(scenario, profile),
        profile: profile,
        userMessages: const [],
      ),
      isMockEvaluation: true,
      scenario: scenario,
      levelLabel: levelLabel,
      categoryLabel: profile.categoryLabel,
      levelCode: levelCode,
      hasSufficientEvidence: false,
      status: EvaluationStatus.insufficientData,
      analyzedMessageIds: analyzedMessageIds,
    );
  }

  /// Caps high scores when the learner only wrote a thin amount of English.
  static int _evidenceCeiling({
    required int practiceTurns,
    required int practiceWords,
    required int weakTurnCount,
    required int totalUserTurns,
  }) {
    var ceiling = 100;
    if (practiceTurns <= 0) return 0;
    if (practiceTurns == 1 && practiceWords < 10) {
      ceiling = 72;
    } else if (practiceTurns == 1 && practiceWords < 16) {
      ceiling = 80;
    } else if (practiceTurns == 1) {
      ceiling = 88;
    } else if (practiceWords < 20) {
      ceiling = 82;
    } else if (practiceWords < 35) {
      ceiling = 90;
    }

    if (totalUserTurns > 0 && weakTurnCount > 0) {
      final weakRatio = weakTurnCount / totalUserTurns;
      if (weakRatio >= 0.5) {
        ceiling = (ceiling - 12).clamp(55, ceiling);
      } else if (weakRatio >= 0.3) {
        ceiling = (ceiling - 6).clamp(60, ceiling);
      }
    }
    return ceiling;
  }

  /// Public helpers for tests.
  static List<ConversationMessage> meaningfulUserMessages(
    List<ConversationMessage> messages,
  ) {
    return messages.where((m) {
      if (!m.isUser) return false;
      return isMeaningfulText(m.text);
    }).toList();
  }

  /// Practice turns only (excludes greetings-only replies).
  ///
  /// [scenarioKey] keeps short interview answers like "Yes" usable when they
  /// are part of a Q&A, while still stripping pure hello/thanks noise.
  static List<ConversationMessage> practiceUserMessages(
    List<ConversationMessage> meaningfulMessages, {
    String? scenarioKey,
  }) {
    // Drop exact duplicate user texts caused by UI/persistence double-saves.
    final seen = <String>{};
    final deduped = <ConversationMessage>[];
    for (final message in meaningfulMessages) {
      final key = message.text.trim().toLowerCase();
      if (key.isEmpty || !seen.add(key)) continue;
      deduped.add(message);
    }
    return deduped
        .where((m) => !isGreetingOnly(m.text, scenarioKey: scenarioKey))
        .toList();
  }

  static bool isMeaningfulText(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return false;
    // Short numeric answers (party size) are valid practice replies.
    if (isShortNumericAnswer(trimmed)) return true;
    if (!RegExp(r'[A-Za-z]').hasMatch(trimmed)) return false;
    if (isGibberish(trimmed)) return false;
    return true;
  }

  /// Bare guest-count answers such as "6" / "12".
  static bool isShortNumericAnswer(String raw) {
    return RegExp(r'^\s*\d{1,2}\s*$').hasMatch(raw);
  }

  /// Counts practice-quality user turns followed by a clarification AI reply.
  ///
  /// Those turns must not reduce Grammar/Vocabulary; Conversation may restore
  /// credit so Mock misunderstanding is not treated as a learner failure.
  static int countAiMisunderstandings(
    List<ConversationMessage> messages, {
    String? scenarioKey,
  }) {
    var count = 0;
    for (var i = 0; i < messages.length - 1; i++) {
      final current = messages[i];
      final next = messages[i + 1];
      if (!current.isUser || !next.isAi) continue;
      if (!isMeaningfulText(current.text) ||
          isGreetingOnly(current.text, scenarioKey: scenarioKey)) {
        continue;
      }
      if (_looksLikeClarificationReply(next.text)) count += 1;
    }
    return count;
  }

  static bool _looksLikeClarificationReply(String text) {
    // Normalize curly apostrophes from Mock reply copy.
    final lower = text.toLowerCase().replaceAll('’', "'");
    return lower.contains("didn't catch") ||
        lower.contains("didn't quite understand") ||
        lower.contains('did not understand') ||
        lower.contains("didn't understand") ||
        lower.contains('not sure i followed') ||
        lower.contains('say it another way') ||
        lower.contains('say that again') ||
        lower.contains('could you rephrase') ||
        lower.contains('can you say that again') ||
        lower.contains('could you say that again') ||
        lower.contains('tell me a little more') ||
        lower.contains('which product you are looking') ||
        lower.contains('where you would like to go') ||
        lower.contains('more about your experience') ||
        (lower.contains('sorry') && lower.contains('again'));
  }

  /// Keyboard-smash / nonsense detector (rule-based, not an LLM).
  static bool isGibberish(String raw) {
    if (isShortNumericAnswer(raw)) return false;
    final words = raw
        .toLowerCase()
        .split(RegExp(r'\s+'))
        .map((w) => w.replaceAll(RegExp(r'[^a-z]'), ''))
        .where((w) => w.isNotEmpty)
        .toList();
    if (words.isEmpty) return true;

    var suspicious = 0;
    for (final word in words) {
      if (word.length <= 2) continue;
      final vowels = RegExp(r'[aeiou]').allMatches(word).length;
      if (word.length >= 4 && vowels == 0) {
        suspicious += 1;
        continue;
      }
      if (RegExp(r'[bcdfghjklmnpqrstvwxz]{4,}').hasMatch(word)) {
        suspicious += 1;
        continue;
      }
      // Repeated character spam: "aaaa", "hahaha" short repeats are ok-ish.
      if (RegExp(r'(.)\1{3,}').hasMatch(word)) {
        suspicious += 1;
      }
    }
    if (words.length == 1 && suspicious > 0) return true;
    return suspicious >= words.length && words.isNotEmpty;
  }

  static bool isGreetingOnly(String raw, {String? scenarioKey}) {
    final cleaned = raw
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z\s]'), ' ')
        .trim();
    if (cleaned.isEmpty) return false;
    const greetings = {
      'hi',
      'hello',
      'hey',
      'hiya',
      'yo',
      'sup',
      'thanks',
      'thank you',
      'thank',
      'bye',
      'goodbye',
      'ok',
      'okay',
    };
    // Yes/no are normal interview / Q&A answers — not greetings — for career
    // and social scenarios. Elsewhere they remain non-practice fillers.
    const yesNo = {'yes', 'no', 'yeah', 'yep', 'nope'};
    final key = (scenarioKey ?? '').toLowerCase();
    final treatYesNoAsPractice = key.contains('job') ||
        key.contains('interview') ||
        key.contains('career') ||
        key.contains('meeting') ||
        key.contains('people') ||
        key.contains('daily');
    final fillers = treatYesNoAsPractice
        ? greetings
        : {...greetings, ...yesNo};
    final compact = cleaned.replaceAll(RegExp(r'\s+'), ' ');
    if (fillers.contains(compact)) return true;
    final parts = compact.split(' ');
    return parts.every(fillers.contains) && parts.length <= 3;
  }

  static int countWords(List<ConversationMessage> userMessages) {
    return userMessages
        .map(
          (m) => m.text
              .trim()
              .split(RegExp(r'\s+'))
              .where((w) => w.isNotEmpty)
              .length,
        )
        .fold<int>(0, (sum, words) => sum + words);
  }

  static String resolveLevelCode(String? levelCode, String levelLabel) {
    final fromCode = levelCode?.trim().toUpperCase();
    if (fromCode != null && RegExp(r'^[ABC][12]$').hasMatch(fromCode)) {
      return fromCode;
    }
    final lower = levelLabel.toLowerCase();
    for (final code in ['c2', 'c1', 'b2', 'b1', 'a2', 'a1']) {
      if (lower.contains(code)) return code.toUpperCase();
    }
    if (lower.contains('beginner') || lower.contains('elementary')) {
      return 'A2';
    }
    if (lower.contains('advanced') || lower.contains('upper')) return 'B2';
    return 'B1';
  }

  List<GrammarCorrection> _collectFindings({
    required List<ConversationMessage> userMessages,
    required String levelCode,
    required String scenarioKey,
  }) {
    final findings = <GrammarCorrection>[];
    final seenRuleIds = <String>{};

    void addFinding(GrammarCorrection finding) {
      // Style tips: one card per rule (avoid repeating politeness tips).
      // Grammar/spelling/vocab: one card per message + rule so each sentence
      // with the same error type still appears.
      final key = finding.kind == EvaluationFindingKind.style
          ? (finding.ruleId ??
              '${finding.kind.name}:${finding.badgeLabel}:${finding.originalText}')
          : '${finding.ruleId ?? finding.kind.name}:'
              '${finding.sourceMessageId ?? ''}:'
              '${finding.originalText.toLowerCase()}';
      if (!seenRuleIds.add(key)) return;
      findings.add(finding);
    }

    for (final message in userMessages) {
      final text = message.text;
      final id = message.id;

      if (RegExp(
        r'would like (?!to\b)\w+',
        caseSensitive: false,
      ).hasMatch(text)) {
        addFinding(
          GrammarCorrection(
            badgeLabel: 'GRAMMAR · VERB FORM',
            originalText: text,
            correctedText: text.replaceFirst(
              RegExp(r'would like (?!to\b)', caseSensitive: false),
              'would like to ',
            ),
            explanation: 'Use "would like to" before an action verb.',
            kind: EvaluationFindingKind.grammar,
            ruleId: 'grammar:would_like_to',
            sourceMessageId: id,
          ),
        );
      }

      // "I want eat meat" → "I want to eat meat" (missing infinitive marker).
      final wantMissingTo = RegExp(
        r'\b((?:i|we|they|you)\s+want)\s+'
        r'(?!to\b)(eat|go|order|book|have|get|try|drink|see|speak|come|leave)\b',
        caseSensitive: false,
      );
      if (wantMissingTo.hasMatch(text)) {
        addFinding(
          GrammarCorrection(
            badgeLabel: 'GRAMMAR · VERB FORM',
            originalText: text,
            correctedText: text.replaceFirstMapped(
              wantMissingTo,
              (m) => '${m.group(1)} to ${m.group(2)}',
            ),
            explanation:
                'Use "want to" before an action verb '
                '(for example, "I want to eat meat").',
            kind: EvaluationFindingKind.grammar,
            ruleId: 'grammar:want_to_verb',
            sourceMessageId: id,
          ),
        );
      }

      // "I need book hotel" → "I need to book..."
      final needMissingTo = RegExp(
        r'\b((?:i|we|they|you)\s+need)\s+'
        r'(?!to\b)(book|eat|go|order|find|buy|get|try|ask|pay)\b',
        caseSensitive: false,
      );
      if (needMissingTo.hasMatch(text)) {
        addFinding(
          GrammarCorrection(
            badgeLabel: 'GRAMMAR · VERB FORM',
            originalText: text,
            correctedText: text.replaceFirstMapped(
              needMissingTo,
              (m) => '${m.group(1)} to ${m.group(2)}',
            ),
            explanation: 'Use "need to" before an action verb.',
            kind: EvaluationFindingKind.grammar,
            ruleId: 'grammar:need_to_verb',
            sourceMessageId: id,
          ),
        );
      }

      // "I looking for..." → "I am looking for..."
      final lookingMissingBe = RegExp(
        r'\b(i)\s+looking\b',
        caseSensitive: false,
      );
      if (lookingMissingBe.hasMatch(text) &&
          !RegExp(r'\bi\s+am\s+looking\b', caseSensitive: false)
              .hasMatch(text)) {
        addFinding(
          GrammarCorrection(
            badgeLabel: 'GRAMMAR · VERB FORM',
            originalText: text,
            correctedText: text.replaceFirstMapped(
              lookingMissingBe,
              (m) => '${m.group(1)} am looking',
            ),
            explanation: 'Use "I am looking" (or "I\'m looking") with continuous forms.',
            kind: EvaluationFindingKind.grammar,
            ruleId: 'grammar:looking_continuous',
            sourceMessageId: id,
          ),
        );
      }

      // "I work Flutter developer" → "I work as a Flutter developer"
      final workAsMissing = RegExp(
        r'\b(i\s+work(?:ed)?)\s+(?!as\b)(flutter|react|python|java|android|ios)\s+(developer|engineer)\b',
        caseSensitive: false,
      );
      if (workAsMissing.hasMatch(text)) {
        addFinding(
          GrammarCorrection(
            badgeLabel: 'GRAMMAR · PREPOSITION',
            originalText: text,
            correctedText: text.replaceFirstMapped(
              workAsMissing,
              (m) => '${m.group(1)} as a ${m.group(2)} ${m.group(3)}',
            ),
            explanation: 'Use "work as a ..." before a job title.',
            kind: EvaluationFindingKind.grammar,
            ruleId: 'grammar:work_as_title',
            sourceMessageId: id,
          ),
        );
      }

      if (RegExp(r'\bi goes\b|\bi has\b|\bi are\b', caseSensitive: false)
          .hasMatch(text)) {
        addFinding(
          GrammarCorrection(
            badgeLabel: 'GRAMMAR · AGREEMENT',
            originalText: text,
            correctedText: text
                .replaceAll(RegExp(r'\bi goes\b', caseSensitive: false), 'I go')
                .replaceAll(
                  RegExp(r'\bi has\b', caseSensitive: false),
                  'I have',
                )
                .replaceAll(RegExp(r'\bi are\b', caseSensitive: false), 'I am'),
            explanation:
                'The subject "I" takes the base form "go", not "goes".',
            kind: EvaluationFindingKind.grammar,
            ruleId: 'grammar:subject_verb_agreement_i',
            sourceMessageId: id,
          ),
        );
      }

      // "She don't like coffee" → "She doesn't like coffee"
      final thirdPersonDont = RegExp(
        r"\b(he|she|it)\s+don'?t\b",
        caseSensitive: false,
      );
      if (thirdPersonDont.hasMatch(text)) {
        addFinding(
          GrammarCorrection(
            badgeLabel: 'GRAMMAR · AGREEMENT',
            originalText: text,
            correctedText: text.replaceFirstMapped(
              thirdPersonDont,
              (m) {
                final subject = m.group(1)!.toLowerCase();
                final display = subject == 'he'
                    ? 'He'
                    : subject == 'she'
                        ? 'She'
                        : 'It';
                // Preserve original casing of the first letter when possible.
                final originalSubject = m.group(1)!;
                final subjectOut = originalSubject[0] == originalSubject[0].toUpperCase()
                    ? display
                    : subject;
                return "$subjectOut doesn't";
              },
            ),
            explanation:
                'Use "doesn\'t" with the third-person singular subjects '
                '"he", "she", and "it".',
            kind: EvaluationFindingKind.grammar,
            ruleId: 'grammar:third_person_doesnt',
            sourceMessageId: id,
          ),
        );
      }

      // "I am work in a company" → "I work in a company"
      final amBareVerb = RegExp(
        r"\b(i\s+am|i'm)\s+"
        r'(work|go|live|study|eat|need|want|like|speak|come|leave)\b'
        r'(?!\s+\w+ing\b)',
        caseSensitive: false,
      );
      if (amBareVerb.hasMatch(text) &&
          !RegExp(
            r"\b(i\s+am|i'm)\s+(a|an|the|from|at|in|on|to|very|really)\b",
            caseSensitive: false,
          ).hasMatch(text)) {
        addFinding(
          GrammarCorrection(
            badgeLabel: 'GRAMMAR · VERB FORM',
            originalText: text,
            correctedText: text.replaceFirstMapped(
              amBareVerb,
              (m) {
                final verb = m.group(2)!;
                return 'I $verb';
              },
            ),
            explanation:
                'Use the present simple here instead of "am" followed '
                'directly by the base verb '
                '(for example, "I work in a company").',
            kind: EvaluationFindingKind.grammar,
            ruleId: 'grammar:am_bare_verb',
            sourceMessageId: id,
          ),
        );
      }

      if (RegExp(r'\barrive to\b', caseSensitive: false).hasMatch(text)) {
        addFinding(
          GrammarCorrection(
            badgeLabel: 'GRAMMAR · PREPOSITION',
            originalText: text,
            correctedText: text.replaceAll(
              RegExp(r'\barrive to\b', caseSensitive: false),
              'arrive at',
            ),
            explanation: 'Use "arrive at" for buildings and places.',
            kind: EvaluationFindingKind.grammar,
            ruleId: 'grammar:arrive_at',
            sourceMessageId: id,
          ),
        );
      }

      if (RegExp(
        r'\bi work(?:ed)? there for\b',
        caseSensitive: false,
      ).hasMatch(text)) {
        addFinding(
          GrammarCorrection(
            badgeLabel: 'GRAMMAR · TENSE',
            originalText: text,
            correctedText: text.replaceFirst(
              RegExp(r'\bi work(?:ed)? there for\b', caseSensitive: false),
              'I have worked there for',
            ),
            explanation:
                'Use the present perfect for experience that continues to now.',
            kind: EvaluationFindingKind.grammar,
            ruleId: 'grammar:present_perfect_experience',
            sourceMessageId: id,
          ),
        );
      }

      if (RegExp(r'\bhow you are\b', caseSensitive: false).hasMatch(text)) {
        addFinding(
          GrammarCorrection(
            badgeLabel: 'GRAMMAR · QUESTION FORM',
            originalText: text,
            correctedText: text.replaceFirst(
              RegExp(r'\bhow you are\b', caseSensitive: false),
              'how are you',
            ),
            explanation: 'Invert the subject and verb in questions.',
            kind: EvaluationFindingKind.grammar,
            ruleId: 'grammar:question_inversion',
            sourceMessageId: id,
          ),
        );
      }

      if (RegExp(r'\bchickens\b', caseSensitive: false).hasMatch(text) &&
          RegExp(r'\b(eat|order|want|like)\b', caseSensitive: false)
              .hasMatch(text)) {
        addFinding(
          GrammarCorrection(
            badgeLabel: 'VOCABULARY · WORD FORM',
            originalText: text,
            correctedText: text.replaceAll(
              RegExp(r'\bchickens\b', caseSensitive: false),
              'chicken',
            ),
            explanation:
                'When talking about food, use "chicken" rather than "chickens".',
            kind: EvaluationFindingKind.vocabulary,
            ruleId: 'vocab:chicken_food',
            sourceMessageId: id,
          ),
        );
      }

      // "I am interesting in football" → "I am interested in football"
      final interestingAdjective = RegExp(
        r"\b(i\s+am|i'm)\s+interesting\s+in\b",
        caseSensitive: false,
      );
      if (interestingAdjective.hasMatch(text)) {
        addFinding(
          GrammarCorrection(
            badgeLabel: 'VOCABULARY · WORD CHOICE',
            originalText: text,
            correctedText: text.replaceFirstMapped(
              interestingAdjective,
              (m) => '${m.group(1)} interested in',
            ),
            explanation:
                'Use "interested in" for your feelings, not "interesting".',
            kind: EvaluationFindingKind.vocabulary,
            ruleId: 'vocab:interested_in',
            sourceMessageId: id,
          ),
        );
      }

      // "Tomoow atin 8 PM" → "atin" before a clock time → "at".
      final atinBeforeTime = RegExp(
        r'\batin\b(?=\s*\d{1,2}(?::\d{2})?\s*(?:am|pm|a\.m\.|p\.m\.)?\b)',
        caseSensitive: false,
      );
      if (atinBeforeTime.hasMatch(text)) {
        addFinding(
          GrammarCorrection(
            badgeLabel: 'GRAMMAR · PREPOSITION',
            originalText: text,
            correctedText: text.replaceAll(
              RegExp(r'\batin\b', caseSensitive: false),
              'at',
            ),
            explanation:
                'Use "at" before clock times '
                '(for example, "at 8 PM").',
            kind: EvaluationFindingKind.grammar,
            ruleId: 'grammar:at_before_time',
            sourceMessageId: id,
          ),
        );
      }

      // "I was eat meat" → "I was eating meat" (was/were + bare verb).
      final wasWereBaseVerb = RegExp(
        r'\b(was|were)\s+'
        r'(eat|go|come|order|drink|buy|get|try|look|need|want|have|make|'
        r'take|give|speak|tell|ask|see|watch|cook|pay|wait|sit|stand)\b',
        caseSensitive: false,
      );
      if (wasWereBaseVerb.hasMatch(text)) {
        addFinding(
          GrammarCorrection(
            badgeLabel: 'GRAMMAR · VERB FORM',
            originalText: text,
            correctedText: text.replaceFirstMapped(
              wasWereBaseVerb,
              (m) {
                final aux = m.group(1)!;
                final verb = m.group(2)!.toLowerCase();
                return '$aux ${_toIngForm(verb)}';
              },
            ),
            explanation:
                'After "was" or "were", use the -ing form '
                '(for example, "I was eating meat").',
            kind: EvaluationFindingKind.grammar,
            ruleId: 'grammar:was_were_ing',
            sourceMessageId: id,
          ),
        );
      }

      // "Yesterday I go to work" → "Yesterday I went to work"
      final pastWithBase = RegExp(
        r'\b(yesterday[^.?!]*)\b(i|we|they|he|she)\s+go\b',
        caseSensitive: false,
      );
      if (pastWithBase.hasMatch(text)) {
        addFinding(
          GrammarCorrection(
            badgeLabel: 'GRAMMAR · TENSE',
            originalText: text,
            correctedText: text.replaceFirstMapped(
              RegExp(r'\b(i|we|they|he|she)\s+go\b', caseSensitive: false),
              (m) {
                final subject = m.group(1)!.toLowerCase();
                if (subject == 'he' || subject == 'she') return '$subject went';
                if (subject == 'i') return 'I went';
                return '${m.group(1)} went';
              },
            ),
            explanation: 'Use the past form after time words like "yesterday".',
            kind: EvaluationFindingKind.grammar,
            ruleId: 'grammar:past_yesterday_go',
            sourceMessageId: id,
          ),
        );
      }

      final spelling = EvaluationSpellingSupport.fixSentence(text, scenarioKey);
      if (spelling != null) {
        final pairs = spelling.replacements
            .map((e) => '"${e.key}" → "${e.value}"')
            .join(', ');
        addFinding(
          GrammarCorrection(
            badgeLabel: 'SPELLING · VOCABULARY',
            originalText: text,
            correctedText: spelling.correctedText,
            explanation: spelling.replacements.length == 1
                ? '${spelling.replacements.first.value[0].toUpperCase()}'
                    '${spelling.replacements.first.value.substring(1)} '
                    'was misspelled.'
                : 'Spelling fixes: $pairs.',
            kind: EvaluationFindingKind.spelling,
            ruleId:
                'spelling:${spelling.replacements.map((e) => e.key.toLowerCase()).join('+')}',
            sourceMessageId: id,
          ),
        );
      }

      if (_includeStyleSuggestions(levelCode) &&
          RegExp(r'\bi want\b', caseSensitive: false).hasMatch(text) &&
          !text.toLowerCase().contains("i'd like") &&
          !text.toLowerCase().contains('i would like') &&
          (scenarioKey.contains('restaurant') ||
              scenarioKey.contains('shop') ||
              scenarioKey.contains('travel'))) {
        final hasWantToGrammar = wantMissingTo.hasMatch(text);
        addFinding(
          GrammarCorrection(
            badgeLabel: 'STYLE · POLITENESS',
            originalText: text,
            correctedText: text.replaceFirst(
              RegExp(r'\bi want\b', caseSensitive: false),
              "I'd like",
            ),
            explanation: hasWantToGrammar
                ? 'Optional style tip: after fixing the verb form, '
                    '"I\'d like to..." often sounds more polite in service situations.'
                : 'This sentence is grammatically fine. In service situations, '
                    '"I\'d like" often sounds more polite than "I want".',
            kind: EvaluationFindingKind.style,
            ruleId: 'style:politeness_i_want',
            sourceMessageId: id,
          ),
        );
      }
    }

    return findings;
  }

  static String _toIngForm(String verb) {
    const irregular = {
      'eat': 'eating',
      'have': 'having',
      'make': 'making',
      'take': 'taking',
      'give': 'giving',
      'come': 'coming',
      'go': 'going',
      'see': 'seeing',
      'sit': 'sitting',
      'get': 'getting',
      'run': 'running',
      'shop': 'shopping',
    };
    final lower = verb.toLowerCase();
    final mapped = irregular[lower];
    if (mapped != null) return mapped;
    if (lower.endsWith('ie')) {
      return '${lower.substring(0, lower.length - 2)}ying';
    }
    if (lower.endsWith('e') && !lower.endsWith('ee')) {
      return '${lower.substring(0, lower.length - 1)}ing';
    }
    return '${lower}ing';
  }

  bool _includeStyleSuggestions(String levelCode) => !_isBeginner(levelCode);

  bool _isBeginner(String levelCode) =>
      levelCode == 'A1' || levelCode == 'A2';

  int _scoreGrammar(
    int grammarErrorCount,
    String levelCode, {
    required int evidenceCeiling,
  }) {
    final penaltyPerError = _isBeginner(levelCode) ? 8 : 12;
    final base =
        evidenceCeiling >= 90 ? 92 : (evidenceCeiling - 4).clamp(50, 88);
    final raw = (base - grammarErrorCount * penaltyPerError).clamp(0, 100);
    return raw > evidenceCeiling ? evidenceCeiling : raw;
  }

  int _scoreVocabulary(
    int vocabIssueCount,
    List<ConversationMessage> userMessages,
    String levelCode, {
    required int evidenceCeiling,
  }) {
    final unique = userMessages
        .expand((m) => m.text.toLowerCase().split(RegExp(r'[^a-z]+')))
        .where((w) => w.length > 2)
        .toSet()
        .length;
    final varietyCredit = switch (levelCode) {
      'A1' || 'A2' => 0,
      'B1' => (unique >= 8 ? 2 : 0),
      _ => (unique >= 12 ? 3 : 0),
    };
    final penalty = _isBeginner(levelCode) ? 8 : 10;
    final base =
        evidenceCeiling >= 90 ? 90 : (evidenceCeiling - 6).clamp(48, 84);
    final raw =
        (base - vocabIssueCount * penalty + varietyCredit).clamp(0, 100);
    return raw > evidenceCeiling ? evidenceCeiling : raw;
  }

  int _scoreConversation(
    List<ConversationMessage> userMessages,
    String levelCode,
    String scenarioKey, {
    required int weakTurnCount,
    required int totalUserTurns,
    required int evidenceCeiling,
    int aiMisunderstandCount = 0,
  }) {
    var score = 58;
    final continuity = ((userMessages.length - 1) * 4).clamp(0, 16);
    score += continuity;

    final pattern = _topicPattern(scenarioKey);
    final onTopicHits = userMessages
        .where(
          (m) => pattern.hasMatch(
            EvaluationSpellingSupport.normalizeForTopic(m.text, scenarioKey),
          ),
        )
        .length;
    score += (onTopicHits * 4).clamp(0, 16);

    if (!_isBeginner(levelCode)) {
      final followUps = userMessages.where((m) => m.text.contains('?')).length;
      score += (followUps * 2).clamp(0, 6);
    }

    if (totalUserTurns > 0 && weakTurnCount > 0) {
      score -= (weakTurnCount * 10).clamp(0, 30);
    }
    // Do not treat Mock clarification after a meaningful user turn as a
    // learner conversation failure — restore credit for those attempts.
    if (aiMisunderstandCount > 0) {
      score += (aiMisunderstandCount * 8).clamp(0, 16);
    }
    if (userMessages.length == 1) {
      score -= 6;
    }

    final raw = score.clamp(0, 100);
    return raw > evidenceCeiling ? evidenceCeiling : raw;
  }

  String _overallSummary({
    required EvaluationStatus status,
    required int? overall,
    required String levelCode,
    required List<CategoryScore> available,
    required bool canScoreGrammar,
    required bool canScoreVocabulary,
    required bool canScoreConversation,
  }) {
    if (status == EvaluationStatus.insufficientData) {
      return 'There was not enough writing yet for a reliable overall score at '
          '$levelCode. Add a fuller reply so Grammar, Vocabulary, or '
          'Conversation can be assessed independently.';
    }
    if (overall == null) {
      final ready = <String>[
        if (canScoreGrammar) 'Grammar',
        if (canScoreVocabulary) 'Vocabulary',
        if (canScoreConversation) 'Conversation',
      ];
      final missing = <String>[
        if (!canScoreGrammar) 'Grammar',
        if (!canScoreVocabulary) 'Vocabulary',
        if (!canScoreConversation) 'Conversation',
      ];
      return 'Partial $levelCode feedback is ready for '
          '${ready.join(', ')}. Overall stays unavailable until at least '
          '$overallMinAvailableCategories categories have evidence'
          '${missing.isEmpty ? '' : ' (still need: ${missing.join(', ')})'}.';
    }
    if (overall >= 90) {
      return 'Strong $levelCode practice — clear and relevant replies.';
    }
    if (overall >= 75) {
      return 'Solid effort for $levelCode — a few evidence-based tweaks will help.';
    }
    if (overall >= 60) {
      return 'Keep practicing at $levelCode: focus on the findings below.';
    }
    return 'More accurate practice turns will help raise your $levelCode scores.';
  }

  String? _strengthsSummary({
    required String scenarioKey,
    required String levelCode,
    required List<ConversationMessage> userMessages,
    required int? grammarScore,
    required int? vocabularyScore,
    required int? conversationScore,
    required List<GrammarCorrection> grammarFindings,
  }) {
    final parts = <String>[];
    if (grammarScore != null && grammarFindings.isEmpty) {
      parts.add(
        'No supported grammar or spelling issues were found in the '
        'patterns we check for $levelCode.',
      );
    }
    if (vocabularyScore != null && vocabularyScore >= 85) {
      parts.add('Your word choice was clear for $levelCode.');
    }
    final normalizedJoin = userMessages
        .map(
          (m) => EvaluationSpellingSupport.normalizeForTopic(
            m.text,
            scenarioKey,
          ),
        )
        .join(' ');
    if (conversationScore != null &&
        _topicPattern(scenarioKey).hasMatch(normalizedJoin)) {
      parts.add('You stayed relevant to this practice scenario.');
    }
    if (parts.isEmpty) return null;
    return parts.join(' ');
  }

  String _coachFeedback({
    required EvaluationStatus status,
    required String scenarioKey,
    required String categoryLabel,
    required String resolvedLevelCode,
    required List<ConversationMessage> userMessages,
    required int grammarCount,
    required int vocabCount,
    required int styleCount,
    required int? grammarScore,
    required int? vocabularyScore,
    required int? conversationScore,
    int aiMisunderstandCount = 0,
  }) {
    final scenarioHint = _scenarioCoachHint(scenarioKey, userMessages);
    if (status == EvaluationStatus.insufficientData) {
      return 'This is not a low score — there was not enough of your own writing '
          'yet to judge categories at $resolvedLevelCode. $scenarioHint';
    }

    final scoredBits = <String>[
      if (grammarScore != null) 'Grammar $grammarScore',
      if (vocabularyScore != null) 'Vocabulary $vocabularyScore',
      if (conversationScore != null) 'Conversation $conversationScore',
    ];
    final opener =
        'In this ${categoryLabel.toLowerCase()} practice at $resolvedLevelCode, '
        'available scores: ${scoredBits.join(', ')}.';
    final partnerNote = aiMisunderstandCount > 0
        ? ' Partner clarifications after clear replies were not counted against '
            'your Grammar or Vocabulary scores.'
        : '';

    if (grammarCount > 0) {
      return '$opener Priority: fix the grammar findings first. Style tips are '
          'optional and do not mean your sentence was wrong.$partnerNote '
          '$scenarioHint';
    }
    if (vocabCount > 0) {
      return '$opener Review the vocabulary notes for more precise wording.'
          '$partnerNote $scenarioHint';
    }
    if (styleCount > 0 && _includeStyleSuggestions(resolvedLevelCode)) {
      return '$opener No grammar errors were detected. The style tips are '
          'optional ways to sound more natural.$partnerNote $scenarioHint';
    }
    if (status == EvaluationStatus.partial) {
      return '$opener Some categories still need more evidence. $scenarioHint';
    }
    return '$opener No supported grammar issues were found. $scenarioHint';
  }

  String _scenarioCoachHint(
    String scenarioKey,
    List<ConversationMessage> userMessages,
  ) {
    final joined = userMessages
        .map(
          (m) => EvaluationSpellingSupport.normalizeForTopic(
            m.text,
            scenarioKey,
          ),
        )
        .join(' ');
    final key = scenarioKey.toLowerCase();
    if (key.contains('job') ||
        key.contains('interview') ||
        key.contains('career')) {
      if (!RegExp(r'experience\w*|responsib\w*|skill\w*|work\w*|role\w*|develop\w*|software')
          .hasMatch(joined)) {
        return 'Next, describe one previous role and a key responsibility.';
      }
      return 'Try adding one concrete example of a skill you used at work.';
    }
    if (key.contains('restaurant')) {
      if (!RegExp(r'\bmenu|order|bill|recommend\b').hasMatch(joined)) {
        return 'Practice asking about the menu or placing a clear order.';
      }
      return 'You can extend the chat by asking about ingredients or the bill.';
    }
    if (key.contains('travel')) {
      return 'Add a clear request about directions, transport, or your room.';
    }
    if (key.contains('shop')) {
      return 'Ask about size, price, or payment to deepen the shopping dialogue.';
    }
    if (key.contains('daily')) {
      return 'Ask a follow-up question to keep everyday conversation moving.';
    }
    if (key.contains('meeting') || key.contains('people')) {
      return 'Share one interest and ask your partner a friendly question.';
    }
    return 'Add one more detailed reply connected to the scenario.';
  }

  List<String> _practiceSuggestions({
    required String scenarioKey,
    required ScenarioConversationProfile profile,
    required List<ConversationMessage> userMessages,
    List<GrammarCorrection> findings = const [],
  }) {
    final joined = userMessages.map((m) => m.text.toLowerCase()).join(' ');
    final suggestions = <String>[];

    void addUnique(String phrase) {
      if (suggestions.any((s) => s.toLowerCase() == phrase.toLowerCase())) {
        return;
      }
      suggestions.add(phrase);
    }

    for (final finding in findings) {
      final corrected = finding.correctedText.trim();
      if (corrected.isNotEmpty && corrected != finding.originalText.trim()) {
        // Prefer short practice templates over dumping full corrected turns.
        continue;
      }
    }

    final key = scenarioKey.toLowerCase();
    if (key.contains('restaurant')) {
      if (!joined.contains('recommend')) {
        addUnique('What would you recommend?');
      }
      if (!RegExp(r'\bmenu\b').hasMatch(joined)) {
        addUnique('Could I see the menu, please?');
      }
      if (!RegExp(r'\bbill\b|\bcheck\b').hasMatch(joined)) {
        addUnique('Could I have the bill, please?');
      }
      if (!RegExp(r'allerg|nut|vegetarian|vegan').hasMatch(joined)) {
        addUnique('Does this dish contain any nuts?');
      }
    } else if (key.contains('job') ||
        key.contains('interview') ||
        key.contains('career')) {
      if (!RegExp(r'experience\w*').hasMatch(joined)) {
        addUnique('Could you tell me about your previous experience?');
      }
      if (!RegExp(r'responsib\w*').hasMatch(joined)) {
        addUnique('What were your main responsibilities?');
      }
      if (!RegExp(r'skill\w*').hasMatch(joined)) {
        addUnique('What skills did you develop in your last role?');
      }
      addUnique('I am excited about this opportunity because...');
    } else if (key.contains('travel')) {
      if (!RegExp(r'\bmetro|bus|train|direction\b').hasMatch(joined)) {
        addUnique('Where is the nearest metro station?');
      }
      if (!RegExp(r'check.?out|late').hasMatch(joined)) {
        addUnique('Could I get a late checkout, please?');
      }
      addUnique('Could you recommend a place nearby?');
    } else if (key.contains('shop')) {
      if (!RegExp(r'\bprice|cost|how much\b').hasMatch(joined)) {
        addUnique('How much does this cost?');
      }
      if (!RegExp(r'\bsize\b').hasMatch(joined)) {
        addUnique('Do you have this in a different size?');
      }
      addUnique('Do you accept card payments?');
    } else if (key.contains('daily')) {
      addUnique('How was your weekend?');
      addUnique('That sounds interesting. Tell me more.');
      addUnique('What about you?');
    } else if (key.contains('meeting') || key.contains('people')) {
      addUnique("It's great to meet you.");
      addUnique('What do you enjoy doing in your free time?');
      addUnique('What brings you here today?');
    }

    for (final phrase in profile.suggestedPhrases) {
      addUnique(phrase);
    }

    return suggestions.take(3).toList();
  }
}
