import 'package:ai_lingo_user_app/core/constants/app_assets.dart';
import 'package:ai_lingo_user_app/features/scenarios/data/scenario_conversation_profiles.dart';
import 'package:ai_lingo_user_app/features/scenarios/models/conversation_models.dart';
import 'package:ai_lingo_user_app/features/scenarios/models/scenario_models.dart';
import 'package:ai_lingo_user_app/features/scenarios/services/travel_mock/travel_entity_extractor.dart';
import 'package:ai_lingo_user_app/features/scenarios/services/travel_mock/travel_intent_detector.dart';
import 'package:ai_lingo_user_app/features/scenarios/services/travel_mock/travel_intents.dart';
import 'package:ai_lingo_user_app/features/scenarios/services/travel_mock/travel_mock_conversation_ai_service.dart';
import 'package:ai_lingo_user_app/features/scenarios/services/travel_mock/travel_session_context.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const scenario = ScenarioItem(
    title: 'Travel',
    description: 'Practice travel conversations',
    meta: '10 min · Travel',
    iconAsset: AppAssets.plane,
  );
  final profile = ScenarioConversationProfiles.forScenario(scenario);
  const extractor = TravelEntityExtractor();
  const detector = TravelIntentDetector();

  TravelIntent intentOf(String text, [TravelSessionContext? context]) {
    final entities = extractor.extract(text);
    return detector.detect(
      rawMessage: text,
      entities: entities,
      context: context ?? TravelSessionContext(),
    );
  }

  test('low-signal input clarifies without advancing destination', () async {
    for (final input in ['hh', 'ggcv', '???', '!!!']) {
      final service = TravelMockConversationAiService(latency: Duration.zero);
      final reply = await service.generateReply(
        scenario: scenario,
        profile: profile,
        history: const [],
        userMessage: input,
      );
      expect(reply.text.toLowerCase(), contains('clarify'), reason: input);
      expect(service.sessionContext.destination, isNull);
      expect(service.sessionContext.topic, TravelTopic.none);
    }
  });

  test('understands London as a short awaited destination', () async {
    final service = TravelMockConversationAiService(latency: Duration.zero);
    await service.generateReply(
      scenario: scenario,
      profile: profile,
      history: const [],
      userMessage: 'Hello',
    );
    expect(service.sessionContext.awaiting, TravelAwaiting.destination);

    final reply = await service.generateReply(
      scenario: scenario,
      profile: profile,
      history: const [],
      userMessage: 'London.',
    );
    expect(service.sessionContext.destination, 'london');
    expect(service.sessionContext.lastIntent, TravelIntent.destination);
    expect(reply.text.toLowerCase(), contains('when'));
  });

  test('detects hotel and flight intents', () {
    expect(intentOf('I need a hotel room'), TravelIntent.hotel);
    expect(intentOf('I need a flight to Paris'), TravelIntent.flight);
  });

  test('understands imperfect booking and destination phrases', () {
    expect(intentOf('I need book hotel'), TravelIntent.hotel);
    expect(intentOf('I need book ticket'), TravelIntent.flight);
    expect(intentOf('I want go Paris'), TravelIntent.destination);
  });

  test('does not invent a confirmed booking or live price', () async {
    final service = TravelMockConversationAiService(latency: Duration.zero);
    final reply = await service.generateReply(
      scenario: scenario,
      profile: profile,
      history: const [],
      userMessage: 'I need a hotel in Dubai',
    );
    final text = reply.text.toLowerCase();
    expect(text, contains('cannot confirm'));
    expect(text, anyOf(contains('availability'), contains('real room')));
    expect(text, isNot(contains('your booking is confirmed')));
    expect(text, isNot(contains('i booked')));
  });

  test('A1 response is shorter and simpler than B1', () async {
    final a1 = TravelMockConversationAiService(latency: Duration.zero);
    final b1 = TravelMockConversationAiService(latency: Duration.zero);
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

  test('hydrateFromHistory restores destination', () {
    final service = TravelMockConversationAiService(latency: Duration.zero);
    service.hydrateFromHistory([
      ConversationMessage(
        id: 'user-1',
        sender: MessageSender.user,
        text: 'I want to travel to London',
        createdAt: DateTime(2026),
      ),
    ]);
    expect(service.sessionContext.destination, 'london');
    expect(service.sessionContext.lastIntent, TravelIntent.destination);
  });
}
