import 'package:ai_lingo_user_app/core/constants/app_assets.dart';
import 'package:ai_lingo_user_app/features/scenarios/data/scenario_conversation_profiles.dart';
import 'package:ai_lingo_user_app/features/scenarios/models/conversation_models.dart';
import 'package:ai_lingo_user_app/features/scenarios/models/scenario_models.dart';
import 'package:ai_lingo_user_app/features/scenarios/services/daily_conversations_mock/daily_conversations_entity_extractor.dart';
import 'package:ai_lingo_user_app/features/scenarios/services/daily_conversations_mock/daily_conversations_intent_detector.dart';
import 'package:ai_lingo_user_app/features/scenarios/services/daily_conversations_mock/daily_conversations_intents.dart';
import 'package:ai_lingo_user_app/features/scenarios/services/daily_conversations_mock/daily_conversations_mock_conversation_ai_service.dart';
import 'package:ai_lingo_user_app/features/scenarios/services/daily_conversations_mock/daily_conversations_session_context.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const scenario = ScenarioItem(
    title: 'Daily Conversations',
    description: 'Small talk, big progress',
    meta: '6 min · Everyday',
    iconAsset: AppAssets.coffee,
  );
  final profile = ScenarioConversationProfiles.forScenario(scenario);
  const extractor = DailyConversationsEntityExtractor();
  const detector = DailyConversationsIntentDetector();

  DailyConversationsIntent intentOf(
    String message, [
    DailyConversationsSessionContext? context,
  ]) {
    final entities = extractor.extract(message);
    return detector.detect(
      rawMessage: message,
      entities: entities,
      context: context ?? DailyConversationsSessionContext(),
    );
  }

  test('gibberish asks for repetition and stores no fake hobbies', () async {
    for (final input in ['hh', 'ggcv', 'bbhhv', '???']) {
      final service = DailyConversationsMockConversationAiService(
        latency: Duration.zero,
      );
      final reply = await service.generateReply(
        scenario: scenario,
        profile: profile,
        history: const [],
        userMessage: input,
      );
      expect(reply.text, 'Sorry, could you say that again?', reason: input);
      expect(
        service.sessionContext.lastIntent,
        DailyConversationsIntent.unknown,
      );
      expect(service.sessionContext.hobbies, isEmpty);
    }
  });

  test('detects and responds to a greeting', () async {
    expect(intentOf('Hello there!'), DailyConversationsIntent.greeting);
    final service = DailyConversationsMockConversationAiService(
      latency: Duration.zero,
    );
    final reply = await service.generateReply(
      scenario: scenario,
      profile: profile,
      history: const [],
      userMessage: 'Hello!',
    );
    expect(reply.text.toLowerCase(), contains('how'));
  });

  test('extracts hobbies and asks a natural follow-up', () async {
    final service = DailyConversationsMockConversationAiService(
      latency: Duration.zero,
    );
    final reply = await service.generateReply(
      scenario: scenario,
      profile: profile,
      history: const [],
      userMessage: 'I enjoy reading and cooking in my free time.',
    );
    expect(service.sessionContext.lastIntent, DailyConversationsIntent.hobbies);
    expect(service.sessionContext.hobbies, containsAll(['reading', 'cooking']));
    expect(reply.text.toLowerCase(), contains('reading'));
  });

  test('understands imperfect routine and work phrases', () {
    expect(
      intentOf('I go work every day'),
      DailyConversationsIntent.dailyRoutine,
    );
    expect(
      intentOf('I play football weekend'),
      DailyConversationsIntent.dailyRoutine,
    );
    expect(
      intentOf('I working Flutter developer'),
      DailyConversationsIntent.workStudy,
    );
  });

  test('pretty good continues a wellbeing exchange naturally', () async {
    final service = DailyConversationsMockConversationAiService(
      latency: Duration.zero,
    );
    await service.generateReply(
      scenario: scenario,
      profile: profile,
      history: const [],
      userMessage: 'How are you?',
    );
    final reply = await service.generateReply(
      scenario: scenario,
      profile: profile,
      history: const [],
      userMessage: 'Pretty good.',
    );
    expect(
      service.sessionContext.lastIntent,
      DailyConversationsIntent.feelings,
    );
    expect(service.sessionContext.mood, 'good');
    expect(reply.text.toLowerCase(), anyOf(contains('glad'), contains('good')));
  });

  test('recognizes plans and asks about details', () async {
    final service = DailyConversationsMockConversationAiService(
      latency: Duration.zero,
    );
    final reply = await service.generateReply(
      scenario: scenario,
      profile: profile,
      history: const [],
      userMessage: 'I am going to visit my family this weekend.',
    );
    expect(service.sessionContext.lastIntent, DailyConversationsIntent.plans);
    expect(service.sessionContext.plans, isNotEmpty);
    expect(reply.text, isNotEmpty);
  });

  test('hydrateFromHistory restores meaningful context only', () {
    final service = DailyConversationsMockConversationAiService(
      latency: Duration.zero,
    );
    service.hydrateFromHistory([
      ConversationMessage(
        id: 'user-1',
        sender: MessageSender.user,
        text: 'I like music and reading.',
        createdAt: DateTime(2026),
      ),
      ConversationMessage(
        id: 'user-2',
        sender: MessageSender.user,
        text: 'ggcv',
        createdAt: DateTime(2026),
      ),
      ConversationMessage(
        id: 'ai-1',
        sender: MessageSender.ai,
        text: 'What do you enjoy about reading?',
        createdAt: DateTime(2026),
      ),
    ]);
    expect(service.sessionContext.hobbies, containsAll(['music', 'reading']));
    expect(service.sessionContext.hobbies, hasLength(2));
  });

  test('A1 response is shorter and simpler than B1', () async {
    final a1 = DailyConversationsMockConversationAiService(
      latency: Duration.zero,
    );
    final b1 = DailyConversationsMockConversationAiService(
      latency: Duration.zero,
    );
    final a1Reply = await a1.generateReply(
      scenario: scenario,
      profile: profile,
      history: const [],
      userMessage: 'Hello',
      levelLabel: 'A1 Beginner',
    );
    final b1Reply = await b1.generateReply(
      scenario: scenario,
      profile: profile,
      history: const [],
      userMessage: 'Hello',
      levelLabel: 'B1 Intermediate',
    );
    expect(a1Reply.text.length, lessThan(b1Reply.text.length));
    expect(a1Reply.text, isNot(equals(b1Reply.text)));
  });
}
