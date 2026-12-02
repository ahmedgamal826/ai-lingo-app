import 'package:ai_lingo_user_app/features/scenarios/data/scenario_conversation_profiles.dart';
import 'package:ai_lingo_user_app/features/scenarios/models/conversation_models.dart';
import 'package:ai_lingo_user_app/features/scenarios/models/scenario_models.dart';
import 'package:ai_lingo_user_app/features/scenarios/services/shopping_mock/shopping_intents.dart';
import 'package:ai_lingo_user_app/features/scenarios/services/shopping_mock/shopping_mock_conversation_ai_service.dart';
import 'package:ai_lingo_user_app/features/scenarios/services/shopping_mock/shopping_session_context.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const scenario = ScenarioItem(
    title: 'Shopping',
    description: 'Practice shopping language',
    meta: '10 min · Daily life',
    iconAsset: 'shopping',
  );
  final profile = ScenarioConversationProfiles.forScenario(scenario);

  test('gibberish asks for a product without polluting context', () async {
    for (final input in ['hh', 'ggcv', 'bbhhv', '???']) {
      final service = ShoppingMockConversationAiService(latency: Duration.zero);
      final reply = await service.generateReply(
        scenario: scenario,
        profile: profile,
        history: const [],
        userMessage: input,
        levelLabel: 'A1 Beginner',
      );
      expect(
        reply.text,
        'Could you tell me which product you are looking for?',
      );
      expect(service.sessionContext.lastIntent, ShoppingIntent.unknown);
      expect(service.sessionContext.products, isEmpty);
      expect(service.sessionContext.awaiting, ShoppingAwaiting.none);
    }
  });

  test('short size answer works while awaiting size', () async {
    final service = ShoppingMockConversationAiService(latency: Duration.zero);
    await service.generateReply(
      scenario: scenario,
      profile: profile,
      history: const [],
      userMessage: 'I am looking for a shirt.',
    );
    expect(service.sessionContext.awaiting, ShoppingAwaiting.size);

    final reply = await service.generateReply(
      scenario: scenario,
      profile: profile,
      history: const [],
      userMessage: 'Medium.',
    );
    expect(service.sessionContext.size, 'medium');
    expect(service.sessionContext.lastIntent, ShoppingIntent.sizeRequest);
    expect(reply.text.toLowerCase(), contains('color'));
  });

  test('understands imperfect product and size phrases', () async {
    final cases = {
      'I looking for medium size': ShoppingIntent.sizeRequest,
      'I looking clothes': ShoppingIntent.productInquiry,
      'I need medium shirt': ShoppingIntent.sizeRequest,
    };
    for (final entry in cases.entries) {
      final service = ShoppingMockConversationAiService(latency: Duration.zero);
      await service.generateReply(
        scenario: scenario,
        profile: profile,
        history: const [],
        userMessage: entry.key,
      );
      expect(service.sessionContext.lastIntent, entry.value, reason: entry.key);
    }
  });

  test('supports payment-method language practice', () async {
    final service = ShoppingMockConversationAiService(latency: Duration.zero);
    final question = await service.generateReply(
      scenario: scenario,
      profile: profile,
      history: const [],
      userMessage: 'How can I pay?',
    );
    expect(service.sessionContext.awaiting, ShoppingAwaiting.paymentChoice);
    expect(question.text.toLowerCase(), contains('payment'));

    final reply = await service.generateReply(
      scenario: scenario,
      profile: profile,
      history: const [],
      userMessage: 'Credit card.',
    );
    expect(service.sessionContext.paymentMethod, 'credit card');
    expect(reply.text.toLowerCase(), contains('pay by credit card'));
  });

  test(
    'returns response teaches a policy question without inventing policy',
    () async {
      final service = ShoppingMockConversationAiService(latency: Duration.zero);
      final reply = await service.generateReply(
        scenario: scenario,
        profile: profile,
        history: const [],
        userMessage: 'Can I return or exchange this jacket?',
      );
      expect(service.sessionContext.lastIntent, ShoppingIntent.returnExchange);
      expect(reply.text.toLowerCase(), contains('return or exchange policy'));
      expect(reply.text.toLowerCase(), contains('real shop'));
    },
  );

  test('never confirms a purchase or completed order', () async {
    final service = ShoppingMockConversationAiService(latency: Duration.zero);
    final reply = await service.generateReply(
      scenario: scenario,
      profile: profile,
      history: const [],
      userMessage: 'I want to buy a blue shirt in medium and pay by card.',
    );
    final text = reply.text.toLowerCase();
    expect(text, isNot(contains('purchase confirmed')));
    expect(text, isNot(contains('order confirmed')));
    expect(text, isNot(contains('purchase complete')));
    expect(text, isNot(contains('order complete')));
  });

  test('hydrateFromHistory restores shopping choices', () {
    final service = ShoppingMockConversationAiService(latency: Duration.zero);
    service.hydrateFromHistory([
      ConversationMessage(
        id: 'user-1',
        sender: MessageSender.user,
        text: 'I am looking for a blue shirt in medium.',
        createdAt: DateTime(2026),
      ),
      ConversationMessage(
        id: 'user-2',
        sender: MessageSender.user,
        text: 'I will use a credit card.',
        createdAt: DateTime(2026),
      ),
    ]);
    expect(service.sessionContext.products, contains('shirt'));
    expect(service.sessionContext.size, 'medium');
    expect(service.sessionContext.color, 'blue');
    expect(service.sessionContext.paymentMethod, 'credit card');
  });

  test('A1 response is shorter and simpler than B1', () async {
    final a1 = ShoppingMockConversationAiService(latency: Duration.zero);
    final b1 = ShoppingMockConversationAiService(latency: Duration.zero);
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
