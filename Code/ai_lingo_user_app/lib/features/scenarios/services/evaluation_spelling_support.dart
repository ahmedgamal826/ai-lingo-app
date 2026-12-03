/// Rule-based spelling helpers for practice evaluation.
///
/// This is intentionally limited: a curated lexicon + small edit distance.
/// It does **not** claim full English spell-checking.
class EvaluationSpellingSupport {
  EvaluationSpellingSupport._();

  /// Shared everyday + CEFR-friendly words used across scenarios.
  static const Set<String> commonWords = {
    'i',
    'am',
    'is',
    'are',
    'was',
    'were',
    'have',
    'has',
    'had',
    'do',
    'does',
    'did',
    'can',
    'could',
    'would',
    'should',
    'will',
    'want',
    'need',
    'like',
    'please',
    'thanks',
    'thank',
    'hello',
    'with',
    'about',
    'from',
    'at',
    'this',
    'that',
    'these',
    'those',
    'very',
    'really',
    'also',
    'because',
    'before',
    'after',
    'today',
    'yesterday',
    'tomorrow',
    'people',
    'person',
    'years',
    'year',
    'month',
    'week',
    'time',
    'good',
    'great',
    'small',
    'large',
    'medium',
    'looking',
    'interested',
    'interesting',
    'tonight',
    'evening',
    'afternoon',
    'quiet',
    'window',
    'together',
    'perfect',
    'possible',
    'guests',
    'guest',
    'ready',
    'eight',
    'near',
    'wait',
    'experience',
    'project',
    'team',
    'work',
    'worked',
    'working',
    'job',
    'role',
    'company',
    'skills',
    'skill',
    'software',
    'developer',
    'engineer',
    'manager',
    'responsibility',
    'responsibilities',
    'strength',
    'strengths',
    'weakness',
    'weaknesses',
    'restaurant',
    'table',
    'reservation',
    'menu',
    'order',
    'ordered',
    'food',
    'drink',
    'water',
    'chicken',
    'beef',
    'fish',
    'lamb',
    'pork',
    'salmon',
    'meat',
    'fried',
    'grilled',
    'baked',
    'roasted',
    'steamed',
    'prefer',
    'preferred',
    'suggest',
    'suggested',
    'something',
    'else',
    'dish',
    'dishes',
    'vegetarian',
    'bill',
    'hotel',
    'flight',
    'airport',
    'metro',
    'train',
    'bus',
    'ticket',
    'luggage',
    'directions',
    'station',
    'price',
    'size',
    'color',
    'colour',
    'discount',
    'return',
    'exchange',
    'payment',
    'card',
    'hobby',
    'hobbies',
    'friend',
    'friends',
    'family',
    'coffee',
    'weekend',
    'morning',
    'football',
    'music',
    'design',
    'study',
    'studies',
    'university',
    'introduction',
    'introduce',
    'meeting',
    'flutter',
    'mobile',
    'apps',
    'application',
    'applications',
    'customer',
    'support',
    'communication',
    'teamwork',
    'leadership',
    'problem',
    'solving',
    'previous',
    'relevant',
    'every',
    'day',
    'visit',
    'nice',
    'meet',
    'herbs',
    'lemon',
    'prepared',
    'preparation',
  };

  static Set<String> lexiconForScenario(String scenarioKey) {
    final key = scenarioKey.toLowerCase();
    final words = {...commonWords};
    if (key.contains('job') ||
        key.contains('interview') ||
        key.contains('career')) {
      words.addAll(const {
        'internship',
        'candidate',
        'qualification',
        'qualifications',
        'achievement',
        'achievements',
        'mentoring',
        'position',
        'employed',
        'employer',
        'career',
        'professional',
      });
    } else if (key.contains('restaurant')) {
      words.addAll(const {
        'dessert',
        'appetizer',
        'starter',
        'allergy',
        'allergies',
        'ingredients',
        'recommend',
        'recommendation',
        'waiter',
        'waitress',
        'seafood',
        'pasta',
        'pizza',
        'salad',
        'soup',
        'burger',
        'steak',
        'takeaway',
        'delivery',
        'fried',
        'grilled',
        'baked',
        'roasted',
        'steamed',
        'beef',
        'fish',
        'lamb',
        'salmon',
        'chicken',
        'vegetarian',
        'vegan',
      });
    } else if (key.contains('travel')) {
      words.addAll(const {
        'passport',
        'boarding',
        'departure',
        'arrival',
        'sightseeing',
        'tourist',
        'reservation',
        'checkout',
        'checkin',
      });
    } else if (key.contains('shop')) {
      words.addAll(const {
        'jacket',
        'shoes',
        'shirt',
        'fitting',
        'receipt',
        'cashier',
        'available',
        'cheaper',
        'expensive',
      });
    } else if (key.contains('daily')) {
      words.addAll(const {
        'routine',
        'breakfast',
        'lunch',
        'dinner',
        'busy',
        'relax',
        'weather',
        'plans',
        'opinion',
      });
    } else if (key.contains('meeting') || key.contains('people')) {
      words.addAll(const {
        'pleasure',
        'hobby',
        'hobbies',
        'interest',
        'interests',
        'linkedin',
        'friendly',
        'introduce',
      });
    }
    return words;
  }

  /// Exact learner typos that must be fixed even when shorter than 4 letters.
  static const Map<String, String> knownTypos = {
    'atin': 'at',
    'tomoow': 'tomorrow',
    'tommorow': 'tomorrow',
    'tommorrow': 'tomorrow',
    'softwre': 'software',
    'deveper': 'developer',
    'developper': 'developer',
    'freind': 'friend',
    'resturant': 'restaurant',
    'restraunt': 'restaurant',
    'becuse': 'because',
    'becouse': 'because',
    'recieve': 'receive',
    'seperate': 'separate',
    'definately': 'definitely',
    'accomodation': 'accommodation',
    'enviroment': 'environment',
    'langauge': 'language',
    'interveiw': 'interview',
    'experiance': 'experience',
  };

  /// Words that must never be rewritten by fuzzy matching (valid English).
  static const Set<String> protectedWords = {
    'fried',
    'grilled',
    'baked',
    'roasted',
    'steamed',
    'fish',
    'beef',
    'lamb',
    'pork',
    'salmon',
    'meat',
    'prefer',
    'suggest',
    'something',
    'friend',
    'friends',
    'flutter',
    'software',
    'developer',
  };

  /// Returns corrected full sentence + list of (wrong, right) pairs, or null.
  static SpellingFixResult? fixSentence(String original, String scenarioKey) {
    final lexicon = lexiconForScenario(scenarioKey);
    final buffer = StringBuffer();
    final replacements = <MapEntry<String, String>>[];
    final pattern = RegExp(r"[A-Za-z']+|[^A-Za-z']+");

    for (final match in pattern.allMatches(original)) {
      final token = match.group(0)!;
      if (!RegExp(r"[A-Za-z]").hasMatch(token)) {
        buffer.write(token);
        continue;
      }

      final leading = RegExp(r"^[^A-Za-z']*").stringMatch(token) ?? '';
      final trailing = RegExp(r"[^A-Za-z']*$").stringMatch(token) ?? '';
      final core = token.substring(
        leading.length,
        token.length - trailing.length,
      );
      if (core.isEmpty) {
        buffer.write(token);
        continue;
      }

      final lower = core.toLowerCase();
      final known = knownTypos[lower];
      if (known != null) {
        final correctedCore = _matchCase(core, known);
        replacements.add(MapEntry(core, correctedCore));
        buffer
          ..write(leading)
          ..write(correctedCore)
          ..write(trailing);
        continue;
      }

      if (lexicon.contains(lower) ||
          protectedWords.contains(lower) ||
          lower.length < 4) {
        buffer.write(token);
        continue;
      }

      final suggestion = closestWord(lower, lexicon);
      // Skip null/same suggestions and never fuzzy-map into protected words
      // from unprotected inputs (blocks fried → friend style false positives).
      if (suggestion == null ||
          suggestion == lower ||
          (protectedWords.contains(suggestion) &&
              !protectedWords.contains(lower))) {
        buffer.write(token);
        continue;
      }

      final correctedCore = _matchCase(core, suggestion);
      replacements.add(MapEntry(core, correctedCore));
      buffer
        ..write(leading)
        ..write(correctedCore)
        ..write(trailing);
    }

    if (replacements.isEmpty) return null;
    return SpellingFixResult(
      correctedText: buffer.toString(),
      replacements: replacements,
    );
  }

  /// Best lexicon candidate within a small edit distance, or null.
  ///
  /// Guards against false positives by requiring the same first letter and a
  /// close length; this keeps "softwre"→"software" while avoiding random
  /// rewrites of already-correct words that are simply outside the lexicon.
  static String? closestWord(String word, Set<String> lexicon) {
    final maxDistance = word.length <= 5 ? 1 : 2;
    String? best;
    var bestDistance = maxDistance + 1;
    for (final candidate in lexicon) {
      if (candidate.isEmpty || word.isEmpty) continue;
      if (candidate[0] != word[0]) continue;
      if ((candidate.length - word.length).abs() > maxDistance) continue;
      // Avoid rewriting long out-of-lexicon words into unrelated near-neighbours.
      if (word.length >= 6 &&
          candidate.substring(0, 2) != word.substring(0, 2)) {
        continue;
      }
      final distance = levenshtein(word, candidate);
      if (distance > 0 &&
          distance <= maxDistance &&
          distance < bestDistance) {
        best = candidate;
        bestDistance = distance;
      }
    }
    return best;
  }

  static int levenshtein(String a, String b) {
    if (a == b) return 0;
    if (a.isEmpty) return b.length;
    if (b.isEmpty) return a.length;

    final prev = List<int>.generate(b.length + 1, (i) => i);
    final curr = List<int>.filled(b.length + 1, 0);

    for (var i = 1; i <= a.length; i++) {
      curr[0] = i;
      for (var j = 1; j <= b.length; j++) {
        final cost = a.codeUnitAt(i - 1) == b.codeUnitAt(j - 1) ? 0 : 1;
        curr[j] = [
          prev[j] + 1,
          curr[j - 1] + 1,
          prev[j - 1] + cost,
        ].reduce((x, y) => x < y ? x : y);
      }
      for (var j = 0; j <= b.length; j++) {
        prev[j] = curr[j];
      }
    }
    return prev[b.length];
  }

  static String _matchCase(String original, String suggestion) {
    if (original.isEmpty) return suggestion;
    if (original == original.toUpperCase()) return suggestion.toUpperCase();
    if (original[0] == original[0].toUpperCase()) {
      return suggestion[0].toUpperCase() + suggestion.substring(1);
    }
    return suggestion;
  }

  /// Applies lexicon fixes so topic matching still works on misspelled text.
  static String normalizeForTopic(String text, String scenarioKey) {
    final fix = fixSentence(text, scenarioKey);
    return (fix?.correctedText ?? text).toLowerCase();
  }
}

class SpellingFixResult {
  const SpellingFixResult({
    required this.correctedText,
    required this.replacements,
  });

  final String correctedText;
  final List<MapEntry<String, String>> replacements;
}
