import '../../models/conversation_models.dart';
import '../smart_mock_shared/smart_mock_dialogue.dart';
import '../smart_mock_shared/smart_mock_level.dart';
import 'daily_conversations_entities.dart';
import 'daily_conversations_intents.dart';
import 'daily_conversations_session_context.dart';

class DailyConversationsResponseGenerator {
  const DailyConversationsResponseGenerator();

  String generate({
    required DailyConversationsIntent intent,
    required DailyConversationsEntities entities,
    required DailyConversationsSessionContext context,
    required ScenarioConversationProfile profile,
    required String levelLabel,
  }) {
    final level = SmartMockLevel.fromLabel(levelLabel);
    final simple =
        level == SmartMockComplexity.a1 || level == SmartMockComplexity.a2;
    final nuanced =
        level == SmartMockComplexity.c1 || level == SmartMockComplexity.c2;

    switch (intent) {
      case DailyConversationsIntent.greeting:
        return simple
            ? 'Hi! How are you today?'
            : nuanced
            ? 'Hello! It’s lovely to see you. How has your day been treating you?'
            : 'Hey! Nice to see you. How’s your day going?';
      case DailyConversationsIntent.wellbeing:
        return simple
            ? 'I’m good, thanks! How are you?'
            : nuanced
            ? 'I’m doing well, thank you. And how have things been with you lately?'
            : 'I’m doing well, thanks! How about you?';
      case DailyConversationsIntent.feelings:
        final positive = const {
          'good',
          'great',
          'fine',
          'okay',
          'ok',
          'happy',
          'excited',
          'better',
          'relaxed',
        }.contains(entities.mood);
        if (positive) {
          return _question(
            context,
            'mood-positive-detail',
            simple
                ? 'That’s good! What made you happy?'
                : nuanced
                ? 'I’m glad to hear that. Was there something in particular that lifted your mood?'
                : 'Glad to hear it! What’s been going well?',
          );
        }
        context.setPending(
          const SmartMockPendingQuestion(
            id: 'talk_about_feelings',
            expected: SmartMockExpectedAnswer.yesNo,
          ),
        );
        return _question(
          context,
          'mood-detail',
          simple
              ? 'I’m sorry. Do you want to talk about it?'
              : nuanced
              ? 'That sounds difficult. Do you want to talk about it, if you feel like sharing?'
              : 'I’m sorry to hear that. Do you want to talk about it?',
        );
      case DailyConversationsIntent.dailyRoutine:
        return _question(
          context,
          'routine-detail',
          simple
              ? 'What do you do after that?'
              : 'That sounds like a steady routine. What part of your day do you enjoy most?',
        );
      case DailyConversationsIntent.workStudy:
        context.setPending(
          const SmartMockPendingQuestion(
            id: 'like_work_study',
            expected: SmartMockExpectedAnswer.yesNo,
          ),
        );
        return _question(
          context,
          'work-study-detail',
          simple
              ? 'Do you like your work or studies?'
              : nuanced
              ? 'Do you enjoy your work or studies these days?'
              : 'Do you like your work or studies?',
        );
      case DailyConversationsIntent.weather:
        final weather = entities.weatherMention ?? 'weather';
        context.setPending(
          const SmartMockPendingQuestion(
            id: 'like_weather',
            expected: SmartMockExpectedAnswer.yesNo,
          ),
        );
        return simple
            ? 'Yes, it is $weather. Do you like it?'
            : 'The $weather weather really changes the feel of the day. Do you like it?';
      case DailyConversationsIntent.hobbies:
        final hobby = entities.hobbies.isNotEmpty
            ? entities.hobbies.first
            : (context.hobbies.isNotEmpty ? context.hobbies.last : 'that');
        return _question(
          context,
          'hobby-detail-$hobby',
          simple
              ? '$hobby sounds fun! How often do you do it?'
              : nuanced
              ? '$hobby sounds rewarding. What first drew you to it?'
              : '$hobby sounds fun! What do you enjoy most about it?',
        );
      case DailyConversationsIntent.food:
        final food = entities.foodMentions.isNotEmpty
            ? entities.foodMentions.first
            : 'food';
        context.setPending(
          SmartMockPendingQuestion(
            id: 'cook_at_home',
            expected: SmartMockExpectedAnswer.yesNo,
            entityHint: food,
          ),
        );
        return simple
            ? 'I like $food too. Do you make it at home?'
            : '$food is always a good topic! Do you make it at home?';
      case DailyConversationsIntent.family:
        context.setPending(
          const SmartMockPendingQuestion(
            id: 'see_family',
            expected: SmartMockExpectedAnswer.yesNo,
          ),
        );
        return simple
            ? 'That’s nice. Do you see your family often?'
            : 'It’s always nice to hear about family. Do you see your family often?';
      case DailyConversationsIntent.opinions:
        return simple
            ? 'That is interesting. Why do you think so?'
            : nuanced
            ? 'That’s an interesting perspective. What experiences led you to that view?'
            : 'That’s interesting. What makes you feel that way?';
      case DailyConversationsIntent.plans:
        return _question(
          context,
          'plan-detail',
          simple
              ? 'That sounds nice! Who will go with you?'
              : nuanced
              ? 'That sounds like something to look forward to. Have you worked out the details yet?'
              : 'That sounds nice! Have you made all the arrangements yet?',
        );
      case DailyConversationsIntent.invitations:
        return simple
            ? 'That sounds fun. Yes, I’d like to!'
            : 'That sounds lovely—thanks for inviting me! What time were you thinking?';
      case DailyConversationsIntent.gratitude:
        return simple
            ? 'You’re welcome!'
            : 'You’re very welcome. I’m glad we chatted!';
      case DailyConversationsIntent.affirmation:
        return _affirmationReply(context, simple, nuanced);
      case DailyConversationsIntent.rejection:
        return _rejectionReply(context, simple, nuanced);
      case DailyConversationsIntent.clarification:
        return simple
            ? 'Of course. I can say it another way.'
            : 'Of course—let me put that another way. Which part was unclear?';
      case DailyConversationsIntent.unknown:
        return _contextualClarification(context, simple);
    }
  }

  String _affirmationReply(
    DailyConversationsSessionContext context,
    bool simple,
    bool nuanced,
  ) {
    final pending = context.lastResolvedPending;
    switch (pending?.id) {
      case 'talk_about_feelings':
        return simple
            ? 'I’m listening. What happened?'
            : nuanced
            ? 'Thank you for trusting me with that. What’s been weighing on you?'
            : 'Of course. What happened?';
      case 'like_work_study':
        return simple
            ? 'That’s great! What do you like most?'
            : 'I’m glad to hear that. What do you enjoy most about it?';
      case 'like_weather':
        return simple
            ? 'Me too! What’s your favorite kind of weather?'
            : 'Nice! What kind of weather do you enjoy most?';
      case 'cook_at_home':
        final food = pending?.entityHint ?? 'it';
        return simple
            ? 'Nice! How do you usually make $food?'
            : 'That sounds lovely. What’s your usual way of making $food?';
      case 'see_family':
        return simple
            ? 'That’s nice. What do you like doing together?'
            : 'That’s wonderful. What do you usually enjoy doing together?';
      default:
        return simple
            ? 'That’s nice. Tell me more.'
            : 'That’s great to hear. Tell me a bit more.';
    }
  }

  String _rejectionReply(
    DailyConversationsSessionContext context,
    bool simple,
    bool nuanced,
  ) {
    final pending = context.lastResolvedPending;
    switch (pending?.id) {
      case 'talk_about_feelings':
        return simple
            ? 'Okay. I’m here if you change your mind. How is your day otherwise?'
            : nuanced
            ? 'Of course — no pressure at all. We can talk about something lighter if you’d like.'
            : 'No problem at all. Want to talk about something else?';
      case 'like_work_study':
        return simple
            ? 'That’s okay. What would you rather do?'
            : 'I understand. What kinds of things do you enjoy more instead?';
      case 'like_weather':
        return simple
            ? 'That’s fair. What weather do you like better?'
            : 'Fair enough. What kind of weather do you prefer?';
      case 'cook_at_home':
        return simple
            ? 'Okay. Where do you usually get it?'
            : 'No problem. Do you usually get it from a restaurant or somewhere nearby?';
      case 'see_family':
        return simple
            ? 'That’s okay. Who are you close to?'
            : 'I understand. Are there other people in your life you see often?';
      default:
        return simple
            ? 'Okay. What would you like to talk about?'
            : 'No problem. What else is on your mind?';
    }
  }

  String _contextualClarification(
    DailyConversationsSessionContext context,
    bool simple,
  ) {
    final pending = context.pendingQuestion;
    switch (pending?.id) {
      case 'talk_about_feelings':
        return 'Do you want to talk about it?';
      case 'like_work_study':
        return 'Do you like your work or studies?';
      case 'like_weather':
        return 'Do you like this weather?';
      case 'cook_at_home':
        return 'Do you make it at home?';
      case 'see_family':
        return 'Do you see your family often?';
      default:
        return simple
            ? 'Sorry, could you say that again?'
            : 'Sorry, could you say that again?';
    }
  }

  String _question(
    DailyConversationsSessionContext context,
    String id,
    String text,
  ) {
    if (!context.askedQuestionIds.add(id)) {
      context.currentQuestionHint = null;
      return 'That’s nice to hear. Tell me more.';
    }
    context.currentQuestionHint = id;
    return text;
  }
}
