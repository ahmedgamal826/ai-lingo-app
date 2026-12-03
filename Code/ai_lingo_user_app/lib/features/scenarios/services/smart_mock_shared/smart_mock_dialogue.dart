import 'smart_mock_text_normalizer.dart';

/// What kind of answer the last AI question expects.
enum SmartMockExpectedAnswer {
  yesNo,
  choice,
  entity,
  freeText,
}

/// Polarity of a short learner reply.
enum SmartMockPolarity {
  affirmative,
  negative,
  maybe,
  none,
}

/// Structured pending question kept in scenario session context.
class SmartMockPendingQuestion {
  const SmartMockPendingQuestion({
    required this.id,
    required this.expected,
    this.entityHint,
    this.choices = const [],
    this.meta = const {},
  });

  /// Stable id used by response generators (e.g. `suggest_dish`).
  final String id;

  final SmartMockExpectedAnswer expected;

  /// Optional entity the question refers to (food, skill, destination…).
  final String? entityHint;

  /// Allowed short answers when [expected] is [SmartMockExpectedAnswer.choice].
  final List<String> choices;

  /// Extra payload for generators (recommended dish, brand, etc.).
  final Map<String, String> meta;
}

/// Shared affirmation / negation / choice helpers for Smart Mock partners.
class SmartMockDialogue {
  SmartMockDialogue._();

  static const List<String> affirmatives = [
    'yes',
    'yeah',
    'yep',
    'yup',
    'sure',
    'ok',
    'okay',
    'of course',
    'absolutely',
    'sounds good',
    'definitely',
    'please',
    'correct',
    'right',
    'i would',
    'i d love',
    'id love',
    'i love to',
    'i would love',
    'i d love to',
    'id love to',
    'go ahead',
    'that works',
    'why not',
    'alright',
    'all right',
  ];

  static const List<String> negatives = [
    'no',
    'nope',
    'nah',
    'not really',
    'no thanks',
    'no thank you',
    'i don t think so',
    'i do not think so',
    'maybe not',
    'not now',
    'not today',
    'never mind',
    'nevermind',
    'pass',
    'i d rather not',
    'id rather not',
  ];

  static const List<String> maybeCues = [
    'maybe',
    'perhaps',
    'not sure',
    'i m not sure',
    'im not sure',
    'possibly',
    'later',
  ];

  static String normalize(String raw) => SmartMockTextNormalizer.normalize(raw);

  static SmartMockPolarity polarityOf(String rawMessage) {
    final text = normalize(rawMessage);
    if (text.isEmpty) return SmartMockPolarity.none;

    // Prefer explicit negation when both cues appear ("yes, but no thanks").
    if (_matchesCueList(text, negatives)) {
      // "no problem" / "yes no worries" style soft replies stay affirmative.
      if (_matchesCueList(text, const ['no problem', 'no worries', 'not a problem'])) {
        return SmartMockPolarity.affirmative;
      }
      return SmartMockPolarity.negative;
    }
    if (_matchesCueList(text, affirmatives)) {
      return SmartMockPolarity.affirmative;
    }
    if (_matchesCueList(text, maybeCues)) {
      return SmartMockPolarity.maybe;
    }
    return SmartMockPolarity.none;
  }

  static bool isAffirmative(String rawMessage) =>
      polarityOf(rawMessage) == SmartMockPolarity.affirmative;

  static bool isNegative(String rawMessage) =>
      polarityOf(rawMessage) == SmartMockPolarity.negative;

  static bool isMaybe(String rawMessage) =>
      polarityOf(rawMessage) == SmartMockPolarity.maybe;

  /// True when the message is mostly a short yes/no/maybe (little else).
  static bool isMostlyPolar(String rawMessage) {
    final text = normalize(rawMessage);
    if (text.isEmpty) return false;
    if (polarityOf(rawMessage) == SmartMockPolarity.none) return false;
    final words = text.split(' ');
    if (words.length <= 6) return true;
    // Longer replies that still lead with yes/no remain polar.
    return words.take(3).any(
          (w) => affirmatives.contains(w) || negatives.contains(w) || maybeCues.contains(w),
        );
  }

  /// Returns the first matching choice token, or null.
  static String? matchChoice(String rawMessage, Iterable<String> choices) {
    final text = normalize(rawMessage);
    if (text.isEmpty) return null;
    for (final choice in choices) {
      final value = choice.trim().toLowerCase();
      if (value.isEmpty) continue;
      if (value.contains(' ')) {
        if (text.contains(value)) return value;
      } else if (RegExp('\\b${RegExp.escape(value)}\\b').hasMatch(text)) {
        return value;
      }
    }
    return null;
  }

  static bool _matchesCueList(String normalized, Iterable<String> cues) {
    return SmartMockTextNormalizer.containsAny(normalized, cues);
  }
}
