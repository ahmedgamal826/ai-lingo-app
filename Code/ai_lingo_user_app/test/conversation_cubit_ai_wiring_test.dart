import 'package:ai_lingo_user_app/core/constants/app_assets.dart';
import 'package:ai_lingo_user_app/features/scenarios/models/conversation_models.dart';
import 'package:ai_lingo_user_app/features/scenarios/models/scenario_models.dart';
import 'package:ai_lingo_user_app/features/scenarios/services/conversation_ai_exception.dart';
import 'package:ai_lingo_user_app/features/scenarios/services/conversation_ai_service.dart';
import 'package:ai_lingo_user_app/features/scenarios/services/daily_conversations_mock/daily_conversations_mock_conversation_ai_service.dart';
import 'package:ai_lingo_user_app/features/scenarios/services/gemini_conversation_ai_service.dart';
import 'package:ai_lingo_user_app/features/scenarios/services/job_interview_mock/job_interview_mock_conversation_ai_service.dart';
import 'package:ai_lingo_user_app/features/scenarios/services/meeting_new_people_mock/meeting_new_people_mock_conversation_ai_service.dart';
import 'package:ai_lingo_user_app/features/scenarios/services/quota_fallback_conversation_ai_service.dart';
import 'package:ai_lingo_user_app/features/scenarios/services/restaurant_mock/restaurant_mock_conversation_ai_service.dart';
import 'package:ai_lingo_user_app/features/scenarios/services/shopping_mock/shopping_mock_conversation_ai_service.dart';
import 'package:ai_lingo_user_app/features/scenarios/services/travel_mock/travel_mock_conversation_ai_service.dart';
import 'package:ai_lingo_user_app/features/scenarios/viewmodels/conversation_cubit.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeAiService implements ConversationAiService {
  _FakeAiService({
    this.failOnReply = false,
    this.failOnOpeningTimes = 0,
  });

  final bool failOnReply;
  final int failOnOpeningTimes;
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
    if (openingCalls <= failOnOpeningTimes) {
      throw const ConversationAiException(
        code: 'timeout',
        userMessage:
            'The AI partner took too long to reply. Check your connection and try again.',
      );
    }
    return ConversationMessage(
      id: 'open-$openingCalls',
      sender: MessageSender.ai,
      text: 'Welcome!',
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
    await Future<void>.delayed(const Duration(milliseconds: 40));
    if (failOnReply) {
      throw const ConversationAiException(
        code: 'no_internet',
        userMessage:
            'No internet connection. Connect to the network and try again.',
      );
    }
    return ConversationMessage(
      id: 'reply-$replyCalls',
      sender: MessageSender.ai,
      text: 'Got it: $userMessage',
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

  const travel = ScenarioItem(
    title: 'Travel',
    description: 'Explore without limits',
    meta: '10 min · Travel',
    iconAsset: AppAssets.plane,
  );

  const job = ScenarioItem(
    title: 'Job Interview',
    description: 'Practice interview answers',
    meta: '10 min · Career',
    iconAsset: AppAssets.briefcaseBusiness,
  );

  const shopping = ScenarioItem(
    title: 'Shopping',
    description: 'Shop with confidence',
    meta: '8 min · Everyday',
    iconAsset: AppAssets.shoppingBag,
  );

  const daily = ScenarioItem(
    title: 'Daily Conversations',
    description: 'Everyday chat',
    meta: '8 min · Everyday',
    iconAsset: AppAssets.coffee,
  );

  const meeting = ScenarioItem(
    title: 'Meeting New People',
    description: 'Social practice',
    meta: '8 min · Social',
    iconAsset: AppAssets.usersRoundIcon,
  );

  test('every scenario uses Gemini with its dedicated Smart Mock fallback', () {
    Type fallbackType(ScenarioItem scenario) {
      final service = ConversationCubit.defaultAiServiceFor(scenario);
      expect(service, isA<QuotaFallbackConversationAiService>());
      final wrapped = service as QuotaFallbackConversationAiService;
      expect(wrapped.primary, isA<GeminiConversationAiService>());
      return wrapped.fallback.runtimeType;
    }

    expect(fallbackType(restaurant), RestaurantMockConversationAiService);
    expect(fallbackType(job), JobInterviewMockConversationAiService);
    expect(fallbackType(travel), TravelMockConversationAiService);
    expect(fallbackType(shopping), ShoppingMockConversationAiService);
    expect(fallbackType(daily), DailyConversationsMockConversationAiService);
    expect(fallbackType(meeting), MeetingNewPeopleMockConversationAiService);

    final restaurantService = ConversationCubit.defaultAiServiceFor(restaurant);
    expect(restaurantService.availability, PartnerAvailability.online);
    expect(
      GeminiConversationAiService.defaultModelName,
      'gemini-3.8-flash',
    );
  });

  test('empty message is ignored and duplicate sends while busy are blocked', () async {
    final fake = _FakeAiService();
    final cubit = ConversationCubit(scenario: restaurant, aiService: fake);

    await cubit.stream.firstWhere(
      (s) => s.messages.isNotEmpty && !s.isAiTyping,
    );

    expect(fake.openingCalls, 1);
    await cubit.sendMessage('   ');
    expect(fake.replyCalls, 0);

    final first = cubit.sendMessage('Hi, I want to order a pizza.');
    final second = cubit.sendMessage('I want a large one.');
    await Future.wait([first, second]);

    expect(fake.replyCalls, 1);
    expect(cubit.state.messages.where((m) => m.isUser).length, 1);

    await cubit.close();
  });

  test('error state surfaces user-facing AI message without mock reply', () async {
    final fake = _FakeAiService(failOnReply: true);
    final cubit = ConversationCubit(scenario: restaurant, aiService: fake);

    await cubit.stream.firstWhere(
      (s) => s.messages.isNotEmpty && !s.isAiTyping,
    );

    await cubit.sendMessage('Hi, I want to order a pizza.');

    expect(cubit.state.status, ConversationStatus.error);
    expect(cubit.state.errorMessage, contains('internet'));
    expect(cubit.state.messages.where((m) => m.isAi).length, 1);
    expect(cubit.state.messages.last.isUser, isTrue);

    await cubit.close();
  });

  test('opening failure allows a single retry without duplicate bootstrap', () async {
    final fake = _FakeAiService(failOnOpeningTimes: 1);
    final cubit = ConversationCubit(scenario: restaurant, aiService: fake);

    await cubit.stream.firstWhere(
      (s) => s.status == ConversationStatus.error && !s.isAiTyping,
    );

    expect(fake.openingCalls, 1);
    expect(cubit.state.messages, isEmpty);
    expect(cubit.state.canRetryOpening, isTrue);
    expect(cubit.state.canSend, isFalse);

    cubit.clearError();
    expect(cubit.state.canRetryOpening, isTrue);

    await cubit.retryOpening();

    expect(fake.openingCalls, 2);
    expect(cubit.state.messages.single.text, 'Welcome!');
    expect(cubit.state.isAiTyping, isFalse);
    expect(cubit.state.status, ConversationStatus.active);

    await cubit.close();
  });

  test('Gemini service rejects empty user messages', () async {
    final service = GeminiConversationAiService();
    await expectLater(
      () => service.generateReply(
        scenario: restaurant,
        profile: restaurantCubitProfile(),
        history: const [],
        userMessage: '  ',
      ),
      throwsA(
        isA<ConversationAiException>().having(
          (e) => e.code,
          'code',
          'empty_message',
        ),
      ),
    );
  });

  test('double retryOpening while locked does not start a second opening', () async {
    final fake = _FakeAiService(failOnOpeningTimes: 1);
    final cubit = ConversationCubit(scenario: restaurant, aiService: fake);

    await cubit.stream.firstWhere(
      (s) => s.status == ConversationStatus.error && !s.isAiTyping,
    );
    expect(fake.openingCalls, 1);

    cubit.clearError();
    final first = cubit.retryOpening();
    final second = cubit.retryOpening();
    await Future.wait([first, second]);

    expect(fake.openingCalls, 2);
    expect(cubit.state.messages, isNotEmpty);

    await cubit.close();
  });
}

ScenarioConversationProfile restaurantCubitProfile() {
  return ScenarioConversationProfile(
    scenarioKey: 'restaurant',
    displayTitle: 'At a restaurant',
    categoryLabel: 'Restaurant',
    levelLabel: 'B1 Intermediate',
    partnerRole: 'a friendly restaurant host',
    openingMessage: 'Welcome!',
    hints: const [],
    replyBank: const [],
    suggestedPhrases: const [],
    coachingCorrection: const GrammarCorrection(
      badgeLabel: 'GRAMMAR',
      originalText: 'a',
      correctedText: 'b',
      explanation: 'c',
    ),
  );
}
