import '../smart_mock_shared/smart_mock_dialogue.dart';
import '../smart_mock_shared/smart_mock_text_normalizer.dart';
import 'meeting_new_people_entities.dart';
import 'meeting_new_people_intents.dart';
import 'meeting_new_people_knowledge.dart';
import 'meeting_new_people_session_context.dart';

class MeetingNewPeopleIntentDetector {
  const MeetingNewPeopleIntentDetector();

  MeetingNewPeopleIntent detect({
    required String rawMessage,
    required MeetingNewPeopleEntities entities,
    required MeetingNewPeopleSessionContext context,
  }) {
    final text = SmartMockTextNormalizer.normalize(rawMessage);
    if (SmartMockTextNormalizer.isLowSignal(rawMessage)) {
      return MeetingNewPeopleIntent.unknown;
    }

    // Resolve pending AI questions before isolated keyword matching.
    final pending = context.pendingQuestion;
    if (pending != null) {
      if (pending.expected == SmartMockExpectedAnswer.yesNo ||
          pending.expected == SmartMockExpectedAnswer.choice) {
        final polarity = SmartMockDialogue.polarityOf(rawMessage);
        if (polarity == SmartMockPolarity.affirmative &&
            SmartMockDialogue.isMostlyPolar(rawMessage)) {
          return MeetingNewPeopleIntent.affirmation;
        }
        if (polarity == SmartMockPolarity.negative &&
            SmartMockDialogue.isMostlyPolar(rawMessage)) {
          return MeetingNewPeopleIntent.rejection;
        }
      }
    }

    if (_isGibberish(text, entities)) {
      return MeetingNewPeopleIntent.unknown;
    }
    if (_has(text, MeetingNewPeopleKnowledge.gratitude)) {
      return MeetingNewPeopleIntent.gratitude;
    }
    if (_has(text, MeetingNewPeopleKnowledge.clarificationCues)) {
      return MeetingNewPeopleIntent.clarification;
    }
    if (text.split(' ').length <= 4 &&
        _has(text, MeetingNewPeopleKnowledge.greetings)) {
      return MeetingNewPeopleIntent.greeting;
    }
    if (entities.name != null) return MeetingNewPeopleIntent.nameShare;
    if (_has(text, MeetingNewPeopleKnowledge.introductionCues)) {
      return MeetingNewPeopleIntent.introduction;
    }
    if (_has(text, MeetingNewPeopleKnowledge.hobbyCues)) {
      return MeetingNewPeopleIntent.hobbies;
    }
    if (_has(text, MeetingNewPeopleKnowledge.socialActivityCues)) {
      return MeetingNewPeopleIntent.socialActivities;
    }
    if (_has(text, MeetingNewPeopleKnowledge.interestCues)) {
      return MeetingNewPeopleIntent.interests;
    }

    if (entities.interests.isNotEmpty) {
      if (context.awaiting == MeetingNewPeopleAwaiting.hobbyDetail) {
        return MeetingNewPeopleIntent.hobbies;
      }
      return MeetingNewPeopleIntent.interests;
    }
    if (entities.activities.isNotEmpty) {
      return MeetingNewPeopleIntent.socialActivities;
    }
    if (entities.education != null) return MeetingNewPeopleIntent.education;
    if (entities.work != null) return MeetingNewPeopleIntent.work;
    if (entities.places.isNotEmpty ||
        _has(text, MeetingNewPeopleKnowledge.placeCues)) {
      return MeetingNewPeopleIntent.places;
    }
    if (_has(text, MeetingNewPeopleKnowledge.opinionCues)) {
      return MeetingNewPeopleIntent.opinions;
    }

    switch (context.awaiting) {
      case MeetingNewPeopleAwaiting.interestDetail:
        if (text.split(' ').length <= 5) {
          return MeetingNewPeopleIntent.interests;
        }
      case MeetingNewPeopleAwaiting.hobbyDetail:
        if (text.split(' ').length <= 5) {
          return MeetingNewPeopleIntent.hobbies;
        }
      case MeetingNewPeopleAwaiting.workDetail:
        if (text.split(' ').length <= 8) return MeetingNewPeopleIntent.work;
      case MeetingNewPeopleAwaiting.none:
        break;
    }
    return MeetingNewPeopleIntent.unknown;
  }

  bool _has(String text, Iterable<String> cues) =>
      SmartMockTextNormalizer.containsAny(text, cues);

  bool _isGibberish(String text, MeetingNewPeopleEntities entities) {
    if (text.isEmpty) return true;
    final words = text.split(' ');
    final known = <String>{
      ...MeetingNewPeopleKnowledge.greetings,
      ...MeetingNewPeopleKnowledge.interestWords,
      ...MeetingNewPeopleKnowledge.socialActivities,
      ...MeetingNewPeopleKnowledge.placeWords,
      'i',
      'am',
      'a',
      'an',
      'my',
      'name',
      'is',
      'like',
      'love',
      'enjoy',
      'work',
      'study',
      'from',
      'yes',
      'no',
      'yeah',
      'yep',
      'nope',
      'sure',
      'ok',
      'okay',
    };
    if (words.any(
      (word) => word.length >= 4 && !RegExp(r'[aeiouy]').hasMatch(word),
    )) {
      return true;
    }
    if (words.length == 1 &&
        !known.contains(text) &&
        !entities.hasAny &&
        (RegExp(r'(.)\1{2,}').hasMatch(text) ||
            RegExp(r'[^aeiouy]{3,}').hasMatch(text))) {
      return true;
    }
    return false;
  }
}
