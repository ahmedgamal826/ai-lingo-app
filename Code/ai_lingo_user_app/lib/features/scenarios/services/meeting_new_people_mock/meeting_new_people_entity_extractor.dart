import '../smart_mock_shared/smart_mock_text_normalizer.dart';
import 'meeting_new_people_entities.dart';
import 'meeting_new_people_knowledge.dart';

class MeetingNewPeopleEntityExtractor {
  const MeetingNewPeopleEntityExtractor();

  MeetingNewPeopleEntities extract(String rawMessage) {
    final text = SmartMockTextNormalizer.normalize(rawMessage);
    final interests = _listed(text, MeetingNewPeopleKnowledge.interestWords);
    final hobbySignal = SmartMockTextNormalizer.containsAny(
      text,
      MeetingNewPeopleKnowledge.hobbyCues,
    );

    return MeetingNewPeopleEntities(
      name: _name(text),
      interests: interests,
      hobbies: hobbySignal ? interests : const [],
      education: _has(text, MeetingNewPeopleKnowledge.educationCues)
          ? rawMessage.trim()
          : null,
      work: _has(text, MeetingNewPeopleKnowledge.workCues)
          ? rawMessage.trim()
          : null,
      places: _listed(text, MeetingNewPeopleKnowledge.placeWords),
      activities: _listed(text, MeetingNewPeopleKnowledge.socialActivities),
    );
  }

  String? _name(String text) {
    final match = RegExp(
      r'\b(?:my name is|call me|i am called|i m called|this is)\s+([a-z]+(?:\s+[a-z]+)?)\b',
    ).firstMatch(text);
    if (match == null) return null;
    final value = match.group(1)!.trim();
    const excluded = {'a student', 'an engineer', 'a developer'};
    return excluded.contains(value) ? null : value;
  }

  bool _has(String text, Iterable<String> cues) =>
      SmartMockTextNormalizer.containsAny(text, cues);

  List<String> _listed(String text, Iterable<String> vocabulary) {
    final found = <String>[];
    for (final item in vocabulary) {
      if (RegExp('\\b${RegExp.escape(item)}\\b').hasMatch(text)) {
        found.add(item);
      }
    }
    return found;
  }
}
