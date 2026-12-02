import '../smart_mock_shared/smart_mock_text_normalizer.dart';
import 'travel_entities.dart';
import 'travel_knowledge.dart';

class TravelEntityExtractor {
  const TravelEntityExtractor();

  TravelEntities extract(String rawMessage) {
    final text = SmartMockTextNormalizer.normalize(rawMessage);
    final destination = _firstListed(text, TravelKnowledge.destinations);
    final transport = _firstListed(text, TravelKnowledge.transportModes);
    final landmarks = _listed(text, TravelKnowledge.knownLandmarks);
    final luggage = _listed(text, TravelKnowledge.luggageCues);

    return TravelEntities(
      destination: destination,
      dateExpression: _date(text),
      duration: _duration(text),
      transportMode: transport,
      hotelNeed: _hotelNeed(text),
      landmarks: landmarks,
      luggageNotes: luggage,
    );
  }

  String? _date(String text) {
    final named = _firstListed(text, TravelKnowledge.dateWords);
    if (named != null) return named;
    final numeric = RegExp(
      r'\b(?:\d{1,2}[/-]\d{1,2}(?:[/-]\d{2,4})?|\d{1,2}(?:st|nd|rd|th)?\s+(?:january|february|march|april|may|june|july|august|september|october|november|december))\b',
    ).firstMatch(text);
    return numeric?.group(0);
  }

  String? _duration(String text) {
    final units = TravelKnowledge.durationUnits.join('|');
    final match = RegExp(
      '\\b(?:\\d+|one|two|three|four|five|six|seven|ten|fourteen)\\s+(?:$units)\\b',
    ).firstMatch(text);
    return match?.group(0);
  }

  bool? _hotelNeed(String text) {
    if (!SmartMockTextNormalizer.containsAny(text, TravelKnowledge.hotelCues)) {
      return null;
    }
    if (RegExp(
      r'\b(?:do not|don t|no|not)\s+(?:need|want|book).{0,15}\b(?:hotel|room|accommodation)\b',
    ).hasMatch(text)) {
      return false;
    }
    return true;
  }

  String? _firstListed(String text, Iterable<String> vocabulary) {
    for (final item in vocabulary) {
      if (_contains(text, item)) return item;
    }
    return null;
  }

  List<String> _listed(String text, Iterable<String> vocabulary) {
    return [
      for (final item in vocabulary)
        if (_contains(text, item)) item,
    ];
  }

  bool _contains(String text, String value) {
    if (value.contains(' ')) return text.contains(value);
    return RegExp('\\b${RegExp.escape(value)}\\b').hasMatch(text);
  }
}
