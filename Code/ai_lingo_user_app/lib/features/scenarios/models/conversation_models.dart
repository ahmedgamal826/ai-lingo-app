import 'scenario_models.dart';

enum MessageSender { ai, user }

enum ConversationStatus {
  ready,
  restoring,
  active,
  evaluating,
  evaluated,
  error,
}

/// How a practice conversation screen should start.
enum PracticeLaunchMode {
  /// Resume latest in-progress session for the scenario, else create new.
  autoResumeOrNew,

  /// Restore a specific sessionId. If completed, fork a linked continuation.
  continueSession,

  /// Always create a brand-new attempt (Try Again).
  freshAttempt,
}

enum PartnerAvailability { demo, online, offline }

class ConversationMessage {
  const ConversationMessage({
    required this.id,
    required this.sender,
    required this.text,
    required this.createdAt,
    this.source,
  });

  final String id;
  final MessageSender sender;
  final String text;
  final DateTime createdAt;

  /// For AI messages: `gemini` or `mock`. Null for user messages.
  final String? source;

  bool get isAi => sender == MessageSender.ai;
  bool get isUser => sender == MessageSender.user;

  ConversationMessage copyWith({
    String? id,
    MessageSender? sender,
    String? text,
    DateTime? createdAt,
    String? source,
  }) {
    return ConversationMessage(
      id: id ?? this.id,
      sender: sender ?? this.sender,
      text: text ?? this.text,
      createdAt: createdAt ?? this.createdAt,
      source: source ?? this.source,
    );
  }
}

class ScenarioConversationProfile {
  const ScenarioConversationProfile({
    required this.scenarioKey,
    required this.displayTitle,
    required this.categoryLabel,
    required this.levelLabel,
    required this.partnerRole,
    required this.openingMessage,
    required this.hints,
    required this.replyBank,
    required this.suggestedPhrases,
    required this.coachingCorrection,
  });

  final String scenarioKey;
  final String displayTitle;
  final String categoryLabel;
  final String levelLabel;
  final String partnerRole;
  final String openingMessage;
  final List<String> hints;
  final List<String> replyBank;
  final List<String> suggestedPhrases;

  /// Mock-evaluator coaching tip when no live grammar hit is found.
  final GrammarCorrection coachingCorrection;

  String get appBarSubtitle => '${levelLabel.toUpperCase()} · CONVERSATION';

  String get evaluationSubtitle =>
      '${categoryLabel.toUpperCase()} · ${levelLabel.toUpperCase()}';
}

/// Finding category for evaluation feedback cards.
enum EvaluationFindingKind { grammar, spelling, vocabulary, style }

/// How complete an evaluation result is across independent categories.
enum EvaluationStatus {
  /// No category had enough evidence to score.
  insufficientData,

  /// At least one category scored; others may still be unavailable.
  partial,

  /// Grammar, Vocabulary, and Conversation were all scored.
  evaluated,
}

class GrammarCorrection {
  const GrammarCorrection({
    required this.badgeLabel,
    required this.originalText,
    required this.correctedText,
    required this.explanation,
    this.kind = EvaluationFindingKind.grammar,
    this.ruleId,
    this.sourceMessageId,
  });

  final String badgeLabel;
  final String originalText;
  final String correctedText;
  final String explanation;
  final EvaluationFindingKind kind;

  /// Stable id used for deduplication (e.g. `style:politeness_i_want`).
  final String? ruleId;

  /// Id of the user message this finding was taken from.
  final String? sourceMessageId;

  bool get isGrammarError =>
      kind == EvaluationFindingKind.grammar ||
      kind == EvaluationFindingKind.spelling;
  bool get isStyleSuggestion => kind == EvaluationFindingKind.style;
  bool get isSpellingError => kind == EvaluationFindingKind.spelling;
}

class CategoryScore {
  const CategoryScore({required this.label, this.score});

  final String label;

  /// Null means the category could not be scored from available evidence.
  final int? score;

  bool get isAvailable => score != null;
}

class ConversationEvaluation {
  const ConversationEvaluation({
    required this.overallScore,
    required this.overallSummary,
    required this.categoryScores,
    required this.corrections,
    required this.coachFeedback,
    required this.suggestedPhrases,
    required this.isMockEvaluation,
    required this.scenario,
    required this.levelLabel,
    required this.categoryLabel,
    this.levelCode,
    this.hasSufficientEvidence = true,
    this.status = EvaluationStatus.evaluated,
    this.strengthsSummary,
    this.analyzedMessageIds = const [],
  });

  /// Null when evidence is insufficient for a numeric overall score.
  final int? overallScore;
  final String overallSummary;
  final List<CategoryScore> categoryScores;
  final List<GrammarCorrection> corrections;
  final String coachFeedback;
  final List<String> suggestedPhrases;
  final bool isMockEvaluation;
  final ScenarioItem scenario;
  final String levelLabel;
  final String categoryLabel;
  final String? levelCode;

  /// True when at least one category could be scored (partial or complete).
  final bool hasSufficientEvidence;

  final EvaluationStatus status;

  /// Shown when there are no correction cards but strengths were observed.
  final String? strengthsSummary;

  /// Chronological message ids that were present when this evaluation ran.
  /// Used to invalidate stale results after new chat turns.
  final List<String> analyzedMessageIds;

  /// True when [currentIds] includes any message not covered by this result.
  bool coversExactMessageIds(List<String> currentIds) {
    if (analyzedMessageIds.isEmpty) return false;
    if (analyzedMessageIds.length != currentIds.length) return false;
    for (var i = 0; i < currentIds.length; i++) {
      if (analyzedMessageIds[i] != currentIds[i]) return false;
    }
    return true;
  }

  String get evaluationSubtitle =>
      '${categoryLabel.toUpperCase()} · ${levelLabel.toUpperCase()}';

  bool get isPartial => status == EvaluationStatus.partial;
  bool get isComplete => status == EvaluationStatus.evaluated;
  bool get isInsufficient => status == EvaluationStatus.insufficientData;

  int get availableCategoryCount =>
      categoryScores.where((c) => c.isAvailable).length;

  int? scoreFor(String label) {
    for (final score in categoryScores) {
      if (score.label.toLowerCase() == label.toLowerCase()) {
        return score.score;
      }
    }
    return null;
  }
}

class ConversationSession {
  const ConversationSession({
    required this.id,
    required this.scenario,
    required this.profile,
    required this.levelLabel,
    required this.messages,
    required this.status,
    required this.partnerAvailability,
    required this.currentHint,
    this.evaluation,
    this.errorMessage,
  });

  final String id;
  final ScenarioItem scenario;
  final ScenarioConversationProfile profile;
  final String levelLabel;
  final List<ConversationMessage> messages;
  final ConversationStatus status;
  final PartnerAvailability partnerAvailability;
  final String currentHint;
  final ConversationEvaluation? evaluation;
  final String? errorMessage;

  int get userMessageCount =>
      messages.where((message) => message.isUser).length;

  bool get canEvaluate =>
      userMessageCount > 0 &&
      status != ConversationStatus.evaluating &&
      evaluation == null;
}
