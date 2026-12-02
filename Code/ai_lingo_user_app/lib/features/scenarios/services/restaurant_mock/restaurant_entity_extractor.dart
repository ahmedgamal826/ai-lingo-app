import 'restaurant_entities.dart';
import 'restaurant_knowledge.dart';
import 'restaurant_text_normalizer.dart';

/// Lightweight entity extractor for Restaurant practice English.
class RestaurantEntityExtractor {
  const RestaurantEntityExtractor();

  static const Map<String, int> _wordNumbers = {
    'one': 1,
    'two': 2,
    'three': 3,
    'four': 4,
    'five': 5,
    'six': 6,
    'seven': 7,
    'eight': 8,
    'nine': 9,
    'ten': 10,
    'eleven': 11,
    'twelve': 12,
  };

  static final String _wordNumberAlt = _wordNumbers.keys.join('|');

  RestaurantEntities extract(String rawMessage) {
    final text = RestaurantTextNormalizer.normalize(rawMessage);

    return RestaurantEntities(
      guestCount: _extractGuestCount(text),
      dateExpression: _extractDate(text),
      timeExpression: _extractTime(text),
      foods: _extractListed(text, RestaurantKnowledge.practiceFoods),
      drinks: _extractListed(text, RestaurantKnowledge.practiceDrinks),
      dietaryPreferences: _extractDietary(text),
      allergies: _extractAllergies(text),
    );
  }

  int? _extractGuestCount(String text) {
    // Avoid treating clock times as party size (e.g. "make it 9 pm").
    final withoutTime = text
        .replaceAll(
          RegExp(r'\b\d{1,2}\s*(?::\d{2})?\s*(?:am|pm)\b'),
          ' ',
        )
        .replaceAll(RegExp(r"\b\d{1,2}\s*o'?clock\b"), ' ')
        .replaceAll(RegExp(r'\bat\s+\d{1,2}\b'), ' ');

    final patterns = <RegExp>[
      // "table for 2" / "for two" / "party of three" / "group of 4"
      RegExp(
        '\\b(?:table\\s+for|for|party\\s+of|group\\s+of|seats?\\s+for)\\s+'
        '(\\d{1,2}|$_wordNumberAlt)\\b',
      ),
      // "4 people" / "two guests"
      RegExp(
        '\\b(\\d{1,2}|$_wordNumberAlt)\\s+'
        '(?:people|persons|guests|diners)\\b',
      ),
      // "there will be two of us" / "just the two of us" / "two of us"
      RegExp(
        '\\b(?:there\\s+(?:will\\s+be|are)\\s+)?'
        '(?:just\\s+(?:the\\s+)?)?'
        '(\\d{1,2}|$_wordNumberAlt)\\s+of\\s+us\\b',
      ),
      // "we are two" / "we're 2" (apostrophe becomes space after normalize)
      RegExp(
        '\\bwe(?:\\s+are|\\s+re)\\s+(\\d{1,2}|$_wordNumberAlt)\\b',
      ),
    ];

    for (final pattern in patterns) {
      final match = pattern.firstMatch(withoutTime);
      if (match != null) {
        final parsed = _parseCount(match.group(1)!);
        if (parsed != null) return parsed;
      }
    }

    // Bare number / word when answering "how many?"
    final bareDigit = RegExp(r'^\s*(\d{1,2})\s*$').firstMatch(text);
    if (bareDigit != null) {
      return int.tryParse(bareDigit.group(1)!);
    }

    final bareWord = RegExp(
      '^\\s*($_wordNumberAlt)\\s*\$',
    ).firstMatch(text);
    if (bareWord != null) {
      return _wordNumbers[bareWord.group(1)!];
    }

    return null;
  }

  int? _parseCount(String raw) {
    final asInt = int.tryParse(raw);
    if (asInt != null) return asInt;
    return _wordNumbers[raw];
  }

  String? _extractDate(String text) {
    final patterns = <RegExp>[
      RegExp(r'\b(today|tonight|tomorrow|this evening)\b'),
      RegExp(
        r'\b(next\s+(?:monday|tuesday|wednesday|thursday|friday|saturday|sunday))\b',
      ),
      RegExp(
        r'\b(on\s+(?:monday|tuesday|wednesday|thursday|friday|saturday|sunday))\b',
      ),
      RegExp(
        r'\b((?:monday|tuesday|wednesday|thursday|friday|saturday|sunday))\b',
      ),
      RegExp(r'\b(\d{1,2}[/-]\d{1,2}(?:[/-]\d{2,4})?)\b'),
    ];
    for (final pattern in patterns) {
      final match = pattern.firstMatch(text);
      if (match != null) return match.group(1);
    }
    return null;
  }

  String? _extractTime(String text) {
    final patterns = <RegExp>[
      RegExp(r'\b(\d{1,2}\s*(?::\d{2})?\s*(?:am|pm))\b'),
      RegExp(r'\b(at\s+\d{1,2}(?:\s*(?::\d{2}))?(?:\s*(?:am|pm))?)\b'),
      RegExp(r"\b(\d{1,2}\s*o'?clock)\b"),
      RegExp(r'\b(noon|midnight)\b'),
    ];
    for (final pattern in patterns) {
      final match = pattern.firstMatch(text);
      if (match != null) {
        return match.group(1)!.replaceFirst(RegExp(r'^at\s+'), '');
      }
    }
    return null;
  }

  List<String> _extractListed(String text, List<String> vocabulary) {
    final found = <String>[];
    for (final item in vocabulary) {
      if (RegExp('\\b${RegExp.escape(item)}\\b').hasMatch(text)) {
        found.add(item);
      }
    }
    return found;
  }

  List<String> _extractDietary(String text) {
    final found = <String>[];
    for (final cue in RestaurantKnowledge.dietaryCues) {
      if (text.contains(cue)) found.add(cue);
    }
    if (RestaurantTextNormalizer.containsAny(
      text,
      RestaurantKnowledge.meatAvoidanceCues,
    )) {
      found.add('no meat');
    }
    return found;
  }

  List<String> _extractAllergies(String text) {
    final found = <String>[];
    const allergyWords = [
      'nuts',
      'peanuts',
      'shellfish',
      'dairy',
      'gluten',
      'eggs',
      'soy',
      'lactose',
    ];
    for (final word in allergyWords) {
      if (RegExp('\\b${RegExp.escape(word)}\\b').hasMatch(text)) {
        found.add(word);
      }
    }
    if (text.contains('allerg') && found.isEmpty) {
      found.add('allergy');
    }
    return found;
  }
}
