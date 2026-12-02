import 'package:ai_lingo_user_app/core/constants/app_assets.dart';
import 'package:ai_lingo_user_app/features/scenarios/data/scenario_conversation_profiles.dart';
import 'package:ai_lingo_user_app/features/scenarios/models/conversation_models.dart';
import 'package:ai_lingo_user_app/features/scenarios/models/scenario_models.dart';
import 'package:ai_lingo_user_app/features/scenarios/services/conversation_ai_exception.dart';
import 'package:ai_lingo_user_app/features/scenarios/services/conversation_ai_service.dart';
import 'package:ai_lingo_user_app/features/scenarios/services/quota_fallback_conversation_ai_service.dart';
import 'package:ai_lingo_user_app/features/scenarios/services/restaurant_mock/restaurant_mock_conversation_ai_service.dart';
import 'package:ai_lingo_user_app/features/scenarios/viewmodels/conversation_cubit.dart';
import 'package:flutter_test/flutter_test.dart';

class _CountingAiService implements ConversationAiService {
  _CountingAiService({
    this.replyError,
    this.replyText = 'Gemini reply',
  });

  final ConversationAiException? replyError;
  final String replyText;
  int openingCalls = 0;
  int replyCalls = 0;

  @override
  PartnerAvailability get availability => PartnerAvailability.online;

  @override
  Future<ConversationMessage> createOpeningMessage({
    required ScenarioItem scenario,
    required ScenarioConversationProfile profile,
    String? levelLabel,
  }) async {
    openingCalls += 1;
    return ConversationMessage(
      id: 'open-$openingCalls',
      sender: MessageSender.ai,
      text: profile.openingMessage,
      createdAt: DateTime.now(),
    );
  }

  @override
  Future<ConversationMessage> generateReply({
    required ScenarioItem scenario,
    required ScenarioConversationProfile profile,
    required List<ConversationMessage> history,
    required String userMessage,
    String? levelLabel,
  }) async {
    replyCalls += 1;
    final error = replyError;
    if (error != null) {
      throw error;
    }
    return ConversationMessage(
      id: 'primary-$replyCalls',
      sender: MessageSender.ai,
      text: replyText,
      createdAt: DateTime.now(),
    );
  }
}

void main() {
  const restaurant = ScenarioItem(
    title: 'Restaurant',
    description: 'Order with confidence',
    meta: '8 min · Everyday',
    iconAsset: AppAssets.utensils,
  );

  final profile = ScenarioConversationProfiles.forScenario(restaurant);

  test('Restaurant default wiring uses Gemini + intelligent Restaurant mock', () {
    final service = ConversationCubit.defaultAiServiceFor(restaurant);
    expect(service, isA<QuotaFallbackConversationAiService>());
    final wrapped = service as QuotaFallbackConversationAiService;
    expect(wrapped.primary.runtimeType.toString(), contains('Gemini'));
    expect(wrapped.fallback, isA<RestaurantMockConversationAiService>());
    expect(wrapped.availability, PartnerAvailability.online);
  });

  test('successful primary reply does not activate fallback', () async {
    final primary = _CountingAiService();
    final fallback = RestaurantMockConversationAiService(latency: Duration.zero);
    final service = QuotaFallbackConversationAiService(
      primary: primary,
      fallback: fallback,
    );

    final reply = await service.generateReply(
      scenario: restaurant,
      profile: profile,
      history: const [],
      userMessage: 'Hi, I want to order a pizza.',
    );

    expect(reply.text, 'Gemini reply');
    expect(primary.replyCalls, 1);
    expect(service.isUsingFallback, isFalse);
  });

  test('quota_exceeded falls back and skips Gemini later', () async {
    final primary = _CountingAiService(
      replyError: const ConversationAiException(
        code: 'quota_exceeded',
        userMessage: 'The AI usage limit was reached.',
      ),
    );
    final service = QuotaFallbackConversationAiService(
      primary: primary,
      fallback: RestaurantMockConversationAiService(latency: Duration.zero),
    );

    final first = await service.generateReply(
      scenario: restaurant,
      profile: profile,
      history: const [],
      userMessage: 'I want to book a table.',
    );
    expect(first.id, startsWith('ai-fallback-'));
    expect(first.text.toLowerCase(), contains('how many'));
    expect(primary.replyCalls, 1);
    expect(service.isUsingFallback, isTrue);

    final second = await service.generateReply(
      scenario: restaurant,
      profile: profile,
      history: [
        ConversationMessage(
          id: 'user-1',
          sender: MessageSender.user,
          text: 'I want to book a table.',
          createdAt: DateTime.now(),
        ),
        first,
      ],
      userMessage: 'Three',
    );
    expect(second.id, startsWith('ai-fallback-'));
    expect(primary.replyCalls, 1);
  });

  test('timeout activates fallback', () async {
    final primary = _CountingAiService(
      replyError: const ConversationAiException(
        code: 'timeout',
        userMessage: 'The AI partner took too long to reply.',
      ),
    );
    final service = QuotaFallbackConversationAiService(
      primary: primary,
      fallback: RestaurantMockConversationAiService(latency: Duration.zero),
    );

    final reply = await service.generateReply(
      scenario: restaurant,
      profile: profile,
      history: const [],
      userMessage: 'What drinks do you have?',
    );
    expect(reply.id, startsWith('ai-fallback-'));
    expect(service.isUsingFallback, isTrue);
    expect(primary.replyCalls, 1);
  });

  test('network failure activates fallback', () async {
    final primary = _CountingAiService(
      replyError: const ConversationAiException(
        code: 'no_internet',
        userMessage: 'No internet connection.',
      ),
    );
    final service = QuotaFallbackConversationAiService(
      primary: primary,
      fallback: RestaurantMockConversationAiService(latency: Duration.zero),
    );

    final reply = await service.generateReply(
      scenario: restaurant,
      profile: profile,
      history: const [],
      userMessage: 'Could I see the menu?',
    );
    expect(reply.id, startsWith('ai-fallback-'));
    expect(service.isUsingFallback, isTrue);
  });

  test('permission and model errors do not fallback', () async {
    for (final code in ['permission_denied', 'model_unavailable']) {
      final primary = _CountingAiService(
        replyError: ConversationAiException(
          code: code,
          userMessage: 'Hard failure',
        ),
      );
      final fallback = _CountingAiService(replyText: 'Should not appear');
      final service = QuotaFallbackConversationAiService(
        primary: primary,
        fallback: fallback,
      );

      await expectLater(
        () => service.generateReply(
          scenario: restaurant,
          profile: profile,
          history: const [],
          userMessage: 'Hi',
        ),
        throwsA(
          isA<ConversationAiException>().having((e) => e.code, 'code', code),
        ),
      );
      expect(fallback.replyCalls, 0);
      expect(service.isUsingFallback, isFalse);
    }
  });

  test('Cubit keeps one user message and stops loading after fallback', () async {
    final primary = _CountingAiService(
      replyError: const ConversationAiException(
        code: 'timeout',
        userMessage: 'Timed out',
      ),
    );
    final service = QuotaFallbackConversationAiService(
      primary: primary,
      fallback: RestaurantMockConversationAiService(latency: Duration.zero),
    );
    final cubit = ConversationCubit(scenario: restaurant, aiService: service);

    await cubit.stream.firstWhere(
      (s) => s.messages.isNotEmpty && !s.isAiTyping,
    );

    await cubit.sendMessage('I want to book a table.');

    expect(cubit.state.isAiTyping, isFalse);
    expect(cubit.state.isSending, isFalse);
    expect(cubit.state.status, ConversationStatus.active);
    expect(cubit.state.errorMessage, isNull);
    expect(cubit.state.messages.where((m) => m.isUser).length, 1);
    expect(cubit.state.messages.last.isAi, isTrue);
    expect(cubit.state.partnerAvailability, PartnerAvailability.demo);
    expect(primary.replyCalls, 1);

    await cubit.sendMessage('Two');
    expect(primary.replyCalls, 1);
    expect(cubit.state.messages.where((m) => m.isUser).length, 2);
    expect(cubit.state.isAiTyping, isFalse);

    await cubit.close();
  });
}
