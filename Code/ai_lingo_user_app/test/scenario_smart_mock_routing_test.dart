import 'package:ai_lingo_user_app/core/constants/app_assets.dart';
import 'package:ai_lingo_user_app/features/scenarios/data/scenario_conversation_profiles.dart';
import 'package:ai_lingo_user_app/features/scenarios/models/conversation_models.dart';
import 'package:ai_lingo_user_app/features/scenarios/models/scenario_models.dart';
import 'package:ai_lingo_user_app/features/scenarios/services/conversation_ai_exception.dart';
import 'package:ai_lingo_user_app/features/scenarios/services/conversation_ai_service.dart';
import 'package:ai_lingo_user_app/features/scenarios/services/daily_conversations_mock/daily_conversations_mock_conversation_ai_service.dart';
import 'package:ai_lingo_user_app/features/scenarios/services/job_interview_mock/job_interview_mock_conversation_ai_service.dart';
import 'package:ai_lingo_user_app/features/scenarios/services/meeting_new_people_mock/meeting_new_people_mock_conversation_ai_service.dart';
import 'package:ai_lingo_user_app/features/scenarios/services/quota_fallback_conversation_ai_service.dart';
import 'package:ai_lingo_user_app/features/scenarios/services/restaurant_mock/restaurant_mock_conversation_ai_service.dart';
import 'package:ai_lingo_user_app/features/scenarios/services/shopping_mock/shopping_mock_conversation_ai_service.dart';
import 'package:ai_lingo_user_app/features/scenarios/services/smart_mock_shared/scenario_smart_mock_resolver.dart';
import 'package:ai_lingo_user_app/features/scenarios/services/travel_mock/travel_mock_conversation_ai_service.dart';
import 'package:flutter_test/flutter_test.dart';

class _FailingPrimary implements ConversationAiService {
  int replyCalls = 0;

  @override
  PartnerAvailability get availability => PartnerAvailability.online;

  @override
  Future<ConversationMessage> createOpeningMessage({
    required ScenarioItem scenario,
    required ScenarioConversationProfile profile,
    String? levelLabel,
  }) async {
    return ConversationMessage(
      id: 'open',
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
    throw const ConversationAiException(
      code: 'quota_exceeded',
      userMessage: 'Quota exceeded',
    );
  }
}

void main() {
  ScenarioItem item(String title, String icon) => ScenarioItem(
        title: title,
        description: 'Practice',
        meta: '8 min',
        iconAsset: icon,
      );

  final scenarios = <ScenarioItem, Type>{
    item('Restaurant', AppAssets.utensils): RestaurantMockConversationAiService,
    item('Job Interview', AppAssets.briefcaseBusiness):
        JobInterviewMockConversationAiService,
    item('Travel', AppAssets.plane): TravelMockConversationAiService,
    item('Shopping', AppAssets.shoppingBag): ShoppingMockConversationAiService,
    item('Daily Conversations', AppAssets.coffee):
        DailyConversationsMockConversationAiService,
    item('Meeting New People', AppAssets.usersRoundIcon):
        MeetingNewPeopleMockConversationAiService,
  };

  test('resolver returns a distinct Smart Mock per scenario', () {
    final types = <Type>{};
    for (final entry in scenarios.entries) {
      final mock = ScenarioSmartMockResolver.forScenario(entry.key);
      expect(mock.runtimeType, entry.value, reason: entry.key.title);
      types.add(mock.runtimeType);
    }
    expect(types.length, scenarios.length);
  });

  test('low-signal replies stay scenario-specific and never rotate banks', () async {
    final job = item('Job Interview', AppAssets.briefcaseBusiness);
    final travel = item('Travel', AppAssets.plane);
    final shopping = item('Shopping', AppAssets.shoppingBag);
    final daily = item('Daily Conversations', AppAssets.coffee);
    final meeting = item('Meeting New People', AppAssets.usersRoundIcon);

    Future<String> clarify(ScenarioItem scenario) async {
      final service = ScenarioSmartMockResolver.forScenario(scenario);
      final profile = ScenarioConversationProfiles.forScenario(scenario);
      final reply = await service.generateReply(
        scenario: scenario,
        profile: profile,
        history: const [],
        userMessage: 'ggcv',
        levelLabel: 'B1 Intermediate',
      );
      expect(reply.sender, MessageSender.ai);
      expect(reply.source, 'mock');
      return reply.text.toLowerCase();
    }

    final jobText = await clarify(job);
    final travelText = await clarify(travel);
    final shoppingText = await clarify(shopping);
    final dailyText = await clarify(daily);
    final meetingText = await clarify(meeting);

    expect(jobText, anyOf(contains('experience'), contains('understand')));
    expect(travelText, anyOf(contains('where'), contains('go'), contains('clarify')));
    expect(
      shoppingText,
      anyOf(contains('product'), contains('looking'), contains('understand')),
    );
    expect(dailyText, anyOf(contains('sorry'), contains('again'), contains('say')));
    expect(
      meetingText,
      anyOf(contains('little more'), contains('tell me'), contains('understand')),
    );

    // Clarifications must not be identical across every scenario.
    final unique = {jobText, travelText, shoppingText, dailyText, meetingText};
    expect(unique.length, greaterThan(1));
  });

  test('quota fallback uses Job Interview mock once and does not re-hit primary',
      () async {
    final scenario = item('Job Interview', AppAssets.briefcaseBusiness);
    final profile = ScenarioConversationProfiles.forScenario(scenario);
    final primary = _FailingPrimary();
    final fallback = JobInterviewMockConversationAiService(latency: Duration.zero);
    final service = QuotaFallbackConversationAiService(
      primary: primary,
      fallback: fallback,
    );

    final first = await service.generateReply(
      scenario: scenario,
      profile: profile,
      history: const [],
      userMessage: 'I worked as a Flutter developer for two years.',
      levelLabel: 'B1 Intermediate',
    );
    expect(primary.replyCalls, 1);
    expect(service.isUsingFallback, isTrue);
    expect(first.sender, MessageSender.ai);
    expect(first.text.toLowerCase(), isNot(contains('interesting. can you share')));

    final second = await service.generateReply(
      scenario: scenario,
      profile: profile,
      history: const [],
      userMessage: 'hh',
      levelLabel: 'B1 Intermediate',
    );
    expect(primary.replyCalls, 1, reason: 'no second Gemini attempt after fallback');
    expect(second.text.toLowerCase(), anyOf(contains('understand'), contains('experience')));
  });
}
