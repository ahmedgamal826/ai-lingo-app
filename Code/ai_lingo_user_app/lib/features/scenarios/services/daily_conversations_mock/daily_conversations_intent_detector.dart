import '../smart_mock_shared/smart_mock_dialogue.dart';
import '../smart_mock_shared/smart_mock_text_normalizer.dart';
import 'daily_conversations_entities.dart';
import 'daily_conversations_intents.dart';
import 'daily_conversations_knowledge.dart';
import 'daily_conversations_session_context.dart';

class DailyConversationsIntentDetector {
  const DailyConversationsIntentDetector();

  DailyConversationsIntent detect({
    required String rawMessage,
    required DailyConversationsEntities entities,
    required DailyConversationsSessionContext context,
  }) {
    final text = SmartMockTextNormalizer.normalize(rawMessage);
    if (SmartMockTextNormalizer.isLowSignal(rawMessage)) {
      return DailyConversationsIntent.unknown;
    }

    // Resolve pending AI questions before isolated keyword matching.
    final pending = context.pendingQuestion;
    if (pending != null) {
      if (pending.expected == SmartMockExpectedAnswer.yesNo ||
          pending.expected == SmartMockExpectedAnswer.choice) {
        final polarity = SmartMockDialogue.polarityOf(rawMessage);
        if (polarity == SmartMockPolarity.affirmative &&
            SmartMockDialogue.isMostlyPolar(rawMessage)) {
          return DailyConversationsIntent.affirmation;
        }
        if (polarity == SmartMockPolarity.negative &&
            SmartMockDialogue.isMostlyPolar(rawMessage)) {
          return DailyConversationsIntent.rejection;
        }
      }
    }

    if (_isGibberish(text)) {
      return DailyConversationsIntent.unknown;
    }
    if (_has(text, DailyConversationsKnowledge.gratitude)) {
      return DailyConversationsIntent.gratitude;
    }
    if (_has(text, DailyConversationsKnowledge.clarificationCues)) {
      return DailyConversationsIntent.clarification;
    }
    if (_has(text, DailyConversationsKnowledge.invitationCues)) {
      return DailyConversationsIntent.invitations;
    }
    if (_has(text, DailyConversationsKnowledge.wellbeingCues)) {
      return DailyConversationsIntent.wellbeing;
    }
    if (text.split(' ').length <= 4 &&
        _has(text, DailyConversationsKnowledge.greetings)) {
      return DailyConversationsIntent.greeting;
    }
    if (_has(text, DailyConversationsKnowledge.feelingCues) ||
        (entities.mood != null &&
            (text.split(' ').length <= 5 ||
                context.awaiting == DailyConversationsAwaiting.moodDetail))) {
      return DailyConversationsIntent.feelings;
    }
    if (_has(text, DailyConversationsKnowledge.planCues) ||
        entities.plans.isNotEmpty) {
      return DailyConversationsIntent.plans;
    }
    if (_has(text, DailyConversationsKnowledge.routineCues)) {
      return DailyConversationsIntent.dailyRoutine;
    }
    if (_has(text, DailyConversationsKnowledge.hobbyCues) ||
        entities.hobbies.isNotEmpty) {
      return DailyConversationsIntent.hobbies;
    }
    if (_has(text, DailyConversationsKnowledge.weatherCues)) {
      return DailyConversationsIntent.weather;
    }
    if (_has(text, DailyConversationsKnowledge.familyCues)) {
      return DailyConversationsIntent.family;
    }
    if (_has(text, DailyConversationsKnowledge.foodWords)) {
      return DailyConversationsIntent.food;
    }
    if (_has(text, DailyConversationsKnowledge.workStudyCues)) {
      return DailyConversationsIntent.workStudy;
    }
    if (_has(text, DailyConversationsKnowledge.opinionCues)) {
      return DailyConversationsIntent.opinions;
    }

    switch (context.awaiting) {
      case DailyConversationsAwaiting.moodDetail:
        if (text.split(' ').length <= 8) {
          return DailyConversationsIntent.feelings;
        }
      case DailyConversationsAwaiting.hobbyDetail:
        if (text.split(' ').length >= 2) {
          return DailyConversationsIntent.hobbies;
        }
      case DailyConversationsAwaiting.planDetail:
        if (text.split(' ').length >= 2) {
          return DailyConversationsIntent.plans;
        }
      case DailyConversationsAwaiting.none:
        break;
    }
    return DailyConversationsIntent.unknown;
  }

  bool _has(String text, Iterable<String> cues) =>
      SmartMockTextNormalizer.containsAny(text, cues);

  bool _isGibberish(String text) {
    if (text.isEmpty) return true;
    final words = text.split(' ');
    if (words.any(
      (word) =>
          (word.length >= 4 &&
              (!RegExp(r'[aeiouy]').hasMatch(word) ||
                  RegExp(r'[^aeiouy]{4,}').hasMatch(word))) ||
          RegExp(r'(.)\1{2,}').hasMatch(word),
    )) {
      return true;
    }
    if (words.length == 1 &&
        (text.length <= 2 && !RegExp(r'[aeiouy]').hasMatch(text) ||
            const {'asdf', 'qwerty', 'zxcv', 'hjkl'}.contains(text))) {
      return true;
    }
    return false;
  }
}
