import '../smart_mock_shared/smart_mock_text_normalizer.dart';
import 'daily_conversations_entities.dart';
import 'daily_conversations_knowledge.dart';

class DailyConversationsEntityExtractor {
  const DailyConversationsEntityExtractor();

  DailyConversationsEntities extract(String rawMessage) {
    final text = SmartMockTextNormalizer.normalize(rawMessage);
    if (_isGibberish(text)) return const DailyConversationsEntities();

    final hobbies = _listed(text, DailyConversationsKnowledge.hobbyWords);
    final foods = _listed(text, DailyConversationsKnowledge.foodWords);
    final weather = _listed(text, DailyConversationsKnowledge.weatherCues);
    final moodWords = _listed(text, DailyConversationsKnowledge.feelingWords);
    final routines =
        SmartMockTextNormalizer.containsAny(
          text,
          DailyConversationsKnowledge.routineCues,
        )
        ? <String>[rawMessage.trim()]
        : const <String>[];
    final plans =
        SmartMockTextNormalizer.containsAny(
          text,
          DailyConversationsKnowledge.planCues,
        )
        ? <String>[rawMessage.trim()]
        : const <String>[];

    return DailyConversationsEntities(
      mood: moodWords.isEmpty ? null : moodWords.first,
      hobbies: hobbies,
      routines: routines,
      plans: plans,
      foodMentions: foods,
      weatherMention: weather.isEmpty ? null : weather.first,
    );
  }

  List<String> _listed(String text, Iterable<String> vocabulary) {
    final found = <String>[];
    for (final item in vocabulary) {
      if (RegExp('\\b${RegExp.escape(item)}\\b').hasMatch(text)) {
        found.add(item);
      }
    }
    return found;
  }

  bool _isGibberish(String text) {
    if (text.isEmpty) return true;
    return text
        .split(' ')
        .any(
          (word) =>
              (word.length >= 4 && !RegExp(r'[aeiouy]').hasMatch(word)) ||
              RegExp(r'(.)\1{2,}').hasMatch(word),
        );
  }
}
