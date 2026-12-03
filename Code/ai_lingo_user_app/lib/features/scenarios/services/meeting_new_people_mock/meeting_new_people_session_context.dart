import '../smart_mock_shared/smart_mock_dialogue.dart';
import 'meeting_new_people_entities.dart';
import 'meeting_new_people_intents.dart';

enum MeetingNewPeopleTopic {
  none,
  introduction,
  interests,
  hobbies,
  education,
  work,
  places,
  social,
  opinions,
}

enum MeetingNewPeopleAwaiting { none, interestDetail, hobbyDetail, workDetail }

class MeetingNewPeopleSessionContext {
  MeetingNewPeopleTopic topic = MeetingNewPeopleTopic.none;
  MeetingNewPeopleAwaiting awaiting = MeetingNewPeopleAwaiting.none;
  MeetingNewPeopleIntent? lastIntent;
  String? currentQuestionHint;

  /// Question the AI just asked that expects a short contextual answer.
  SmartMockPendingQuestion? pendingQuestion;

  /// Pending question resolved by the latest affirmation / rejection.
  SmartMockPendingQuestion? lastResolvedPending;

  SmartMockPolarity lastPolarity = SmartMockPolarity.none;

  String? name;
  final List<String> interests = [];
  final List<String> hobbies = [];
  final List<String> education = [];
  final List<String> work = [];
  final List<String> places = [];
  final List<String> activities = [];
  final Set<String> askedQuestionIds = {};
  int turnCount = 0;

  void setPending(SmartMockPendingQuestion question) {
    pendingQuestion = question;
  }

  void clearPending() {
    pendingQuestion = null;
  }

  void applyTurn({
    required MeetingNewPeopleIntent intent,
    required MeetingNewPeopleEntities entities,
    required String rawMessage,
  }) {
    turnCount++;
    lastIntent = intent;
    if (intent == MeetingNewPeopleIntent.unknown ||
        intent == MeetingNewPeopleIntent.clarification ||
        intent == MeetingNewPeopleIntent.greeting ||
        intent == MeetingNewPeopleIntent.gratitude) {
      return;
    }

    if (entities.name != null) name = entities.name;
    if (intent == MeetingNewPeopleIntent.interests) {
      for (final value in entities.interests) {
        _add(interests, value);
      }
    }
    if (intent == MeetingNewPeopleIntent.hobbies) {
      final values = entities.hobbies.isNotEmpty
          ? entities.hobbies
          : entities.interests;
      for (final value in values) {
        _add(hobbies, value);
      }
    }
    if (entities.education != null) _add(education, entities.education!);
    if (entities.work != null) _add(work, entities.work!);
    for (final value in entities.places) {
      _add(places, value);
    }
    for (final value in entities.activities) {
      _add(activities, value);
    }

    switch (intent) {
      case MeetingNewPeopleIntent.affirmation:
      case MeetingNewPeopleIntent.rejection:
        lastResolvedPending = pendingQuestion;
        lastPolarity = SmartMockDialogue.polarityOf(rawMessage);
        pendingQuestion = null;
      case MeetingNewPeopleIntent.introduction:
      case MeetingNewPeopleIntent.nameShare:
        topic = MeetingNewPeopleTopic.introduction;
        awaiting = MeetingNewPeopleAwaiting.interestDetail;
        _clearResolvedPolarity();
      case MeetingNewPeopleIntent.interests:
        topic = MeetingNewPeopleTopic.interests;
        awaiting = MeetingNewPeopleAwaiting.interestDetail;
        _clearResolvedPolarity();
      case MeetingNewPeopleIntent.hobbies:
        topic = MeetingNewPeopleTopic.hobbies;
        awaiting = MeetingNewPeopleAwaiting.hobbyDetail;
        _clearResolvedPolarity();
      case MeetingNewPeopleIntent.education:
        topic = MeetingNewPeopleTopic.education;
        awaiting = MeetingNewPeopleAwaiting.none;
        _clearResolvedPolarity();
      case MeetingNewPeopleIntent.work:
        topic = MeetingNewPeopleTopic.work;
        awaiting = MeetingNewPeopleAwaiting.workDetail;
        _clearResolvedPolarity();
      case MeetingNewPeopleIntent.places:
        topic = MeetingNewPeopleTopic.places;
        awaiting = MeetingNewPeopleAwaiting.none;
        _clearResolvedPolarity();
      case MeetingNewPeopleIntent.socialActivities:
        topic = MeetingNewPeopleTopic.social;
        awaiting = MeetingNewPeopleAwaiting.none;
        _clearResolvedPolarity();
      case MeetingNewPeopleIntent.opinions:
        topic = MeetingNewPeopleTopic.opinions;
        awaiting = MeetingNewPeopleAwaiting.none;
        _clearResolvedPolarity();
      case MeetingNewPeopleIntent.greeting:
      case MeetingNewPeopleIntent.gratitude:
      case MeetingNewPeopleIntent.clarification:
      case MeetingNewPeopleIntent.unknown:
        break;
    }
  }

  void _clearResolvedPolarity() {
    lastResolvedPending = null;
    lastPolarity = SmartMockPolarity.none;
  }

  void _add(List<String> target, String value) {
    if (value.isNotEmpty && !target.contains(value)) target.add(value);
  }
}
