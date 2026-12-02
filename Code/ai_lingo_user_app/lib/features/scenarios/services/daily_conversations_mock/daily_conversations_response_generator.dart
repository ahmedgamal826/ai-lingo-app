import '../../models/conversation_models.dart';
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
        return _question(
          context,
          'mood-detail',
          simple
              ? 'I’m sorry. Do you want to talk about it?'
              : nuanced
              ? 'That sounds difficult. If you feel like sharing, what has been weighing on you?'
              : 'I’m sorry to hear that. Want to tell me what happened?',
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
        return _question(
          context,
          'work-study-detail',
          simple
              ? 'Do you like your work or studies?'
              : 'How are things going with work or your studies these days?',
        );
      case DailyConversationsIntent.weather:
        final weather = entities.weatherMention ?? 'weather';
        return simple
            ? 'Yes, it is $weather. Do you like it?'
            : 'The $weather weather really changes the feel of the day. Do you enjoy it?';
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
        return simple
            ? 'I like $food too. Do you make it at home?'
            : '$food is always a good topic! Do you usually make it yourself or get it somewhere nearby?';
      case DailyConversationsIntent.family:
        return simple
            ? 'That’s nice. Do you see your family often?'
            : 'It’s always nice to hear about family. Do you get to spend much time together?';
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
      case DailyConversationsIntent.clarification:
        return simple
            ? 'Of course. I can say it another way.'
            : 'Of course—let me put that another way. Which part was unclear?';
      case DailyConversationsIntent.unknown:
        return 'Sorry, could you say that again?';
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
