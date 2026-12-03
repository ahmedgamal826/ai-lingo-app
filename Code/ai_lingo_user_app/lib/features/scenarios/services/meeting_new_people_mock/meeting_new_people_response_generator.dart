import '../../models/conversation_models.dart';
import '../smart_mock_shared/smart_mock_dialogue.dart';
import '../smart_mock_shared/smart_mock_level.dart';
import 'meeting_new_people_entities.dart';
import 'meeting_new_people_intents.dart';
import 'meeting_new_people_session_context.dart';

class MeetingNewPeopleResponseGenerator {
  const MeetingNewPeopleResponseGenerator();

  String generate({
    required MeetingNewPeopleIntent intent,
    required MeetingNewPeopleEntities entities,
    required MeetingNewPeopleSessionContext context,
    required ScenarioConversationProfile profile,
    required String levelLabel,
  }) {
    final level = SmartMockLevel.fromLabel(levelLabel);
    final simple =
        level == SmartMockComplexity.a1 || level == SmartMockComplexity.a2;

    switch (intent) {
      case MeetingNewPeopleIntent.greeting:
        return simple
            ? 'Hi! I’m Alex. What’s your name?'
            : 'Hi! I’m Alex. It’s nice to meet you. What should I call you?';
      case MeetingNewPeopleIntent.introduction:
        return _question(
          context,
          'introduction-interests',
          simple
              ? 'Nice to meet you. What do you enjoy?'
              : 'It’s nice to meet you. What kinds of things do you enjoy in your free time?',
        );
      case MeetingNewPeopleIntent.nameShare:
        final name = entities.name ?? context.name;
        return _question(
          context,
          'name-interests',
          simple
              ? 'Nice to meet you${name == null ? '' : ', $name'}. What do you enjoy?'
              : 'It’s great to meet you${name == null ? '' : ', $name'}. What are you interested in?',
        );
      case MeetingNewPeopleIntent.interests:
        final interest = entities.interests.isNotEmpty
            ? entities.interests.first
            : (context.interests.isNotEmpty ? context.interests.last : null);
        return _question(
          context,
          'interest-detail-${interest ?? 'general'}',
          simple
              ? '${interest == null ? 'That sounds nice' : 'I like hearing about $interest'}. What do you like about it?'
              : '${interest == null ? 'That sounds interesting' : '$interest is a great topic'}. What do you enjoy most about it?',
        );
      case MeetingNewPeopleIntent.hobbies:
        final hobby = entities.hobbies.isNotEmpty
            ? entities.hobbies.first
            : (entities.interests.isNotEmpty
                  ? entities.interests.first
                  : (context.hobbies.isNotEmpty ? context.hobbies.last : null));
        return _question(
          context,
          'hobby-detail-${hobby ?? 'general'}',
          simple
              ? 'That sounds fun. How often do you do it?'
              : '${hobby == null ? 'That sounds like a fun hobby' : '$hobby sounds enjoyable'}. How did you get started?',
        );
      case MeetingNewPeopleIntent.education:
        return _question(
          context,
          'education-enjoyment',
          simple
              ? 'That sounds good. What do you like about your studies?'
              : 'That sounds interesting. What part of your studies do you enjoy most?',
        );
      case MeetingNewPeopleIntent.work:
        return _question(
          context,
          'work-enjoyment',
          simple
              ? 'That sounds interesting. What do you like about your work?'
              : 'It’s nice to learn what you do. What part of your work do you find most enjoyable?',
        );
      case MeetingNewPeopleIntent.places:
        return _question(
          context,
          'place-favorite',
          simple
              ? 'That sounds like a nice place. What do you like there?'
              : 'That sounds like an interesting place. What do you enjoy most about it?',
        );
      case MeetingNewPeopleIntent.socialActivities:
        if (simple) {
          context.setPending(
            const SmartMockPendingQuestion(
              id: 'activity_frequency',
              expected: SmartMockExpectedAnswer.yesNo,
            ),
          );
        }
        return _question(
          context,
          'activity-experience',
          simple
              ? 'That sounds fun. Do you go often?'
              : 'That sounds like a good way to meet people. What do you enjoy about it?',
        );
      case MeetingNewPeopleIntent.opinions:
        return simple
            ? 'That’s a good point. I like hearing different ideas.'
            : 'That’s an interesting perspective. I enjoy hearing how different people see things.';
      case MeetingNewPeopleIntent.gratitude:
        return simple
            ? 'You’re welcome. It was nice talking with you.'
            : 'You’re welcome. I’m enjoying getting to know you.';
      case MeetingNewPeopleIntent.affirmation:
        return _affirmationReply(context, simple);
      case MeetingNewPeopleIntent.rejection:
        return _rejectionReply(context, simple);
      case MeetingNewPeopleIntent.clarification:
        return simple
            ? 'Of course. I was asking what you enjoy doing.'
            : 'Of course. I meant: what activities or interests do you enjoy in your free time?';
      case MeetingNewPeopleIntent.unknown:
        return _contextualClarification(context, simple);
    }
  }

  String _affirmationReply(
    MeetingNewPeopleSessionContext context,
    bool simple,
  ) {
    final pending = context.lastResolvedPending;
    if (pending?.id == 'activity_frequency') {
      return simple
          ? 'That’s great! What do you enjoy most about it?'
          : 'That’s great! What do you enjoy most about it?';
    }
    return simple
        ? 'That’s nice. Tell me more.'
        : 'That’s great to hear. Tell me a little more.';
  }

  String _rejectionReply(
    MeetingNewPeopleSessionContext context,
    bool simple,
  ) {
    final pending = context.lastResolvedPending;
    if (pending?.id == 'activity_frequency') {
      return simple
          ? 'No problem. What do you enjoy instead?'
          : 'No problem. What do you enjoy instead?';
    }
    return simple
        ? 'Okay. What else do you enjoy?'
        : 'Understood. What else do you enjoy doing?';
  }

  String _contextualClarification(
    MeetingNewPeopleSessionContext context,
    bool simple,
  ) {
    final pending = context.pendingQuestion;
    if (pending?.id == 'activity_frequency') {
      return 'Do you go often?';
    }
    return simple
        ? 'Could you tell me a little more about that?'
        : 'Could you tell me a little more about that?';
  }

  String _question(
    MeetingNewPeopleSessionContext context,
    String id,
    String text,
  ) {
    if (!context.askedQuestionIds.add(id)) {
      context.currentQuestionHint = null;
      return 'That’s nice to know. Tell me something else you enjoy.';
    }
    context.currentQuestionHint = id;
    return text;
  }
}
