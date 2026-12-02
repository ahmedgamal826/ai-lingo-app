import 'package:ai_lingo_user_app/core/constants/app_assets.dart';
import 'package:ai_lingo_user_app/features/scenarios/data/scenario_conversation_profiles.dart';
import 'package:ai_lingo_user_app/features/scenarios/models/conversation_models.dart';
import 'package:ai_lingo_user_app/features/scenarios/models/scenario_models.dart';
import 'package:ai_lingo_user_app/features/scenarios/services/conversation_ai_exception.dart';
import 'package:ai_lingo_user_app/features/scenarios/services/conversation_ai_service.dart';
import 'package:ai_lingo_user_app/features/scenarios/services/gemini_conversation_ai_service.dart';
import 'package:ai_lingo_user_app/features/scenarios/services/job_interview_mock/job_interview_mock_conversation_ai_service.dart';
import 'package:ai_lingo_user_app/features/scenarios/services/mock_conversation_evaluation_service.dart';
import 'package:ai_lingo_user_app/features/scenarios/services/quota_fallback_conversation_ai_service.dart';
import 'package:ai_lingo_user_app/features/scenarios/services/smart_mock_shared/scenario_smart_mock_resolver.dart';
import 'package:ai_lingo_user_app/features/scenarios/services/travel_mock/travel_mock_conversation_ai_service.dart';
import 'package:flutter_test/flutter_test.dart';

class _SoftFailPrimary implements ConversationAiService {
  _SoftFailPrimary(this.code);
  final String code;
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
      source: 'gemini',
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
    throw ConversationAiException(
      code: code,
      userMessage: 'Soft failure: $code',
    );
  }
}

void main() {
  ConversationMessage user(String text, {String? id}) => ConversationMessage(
        id: id ?? 'u-${text.hashCode}',
        sender: MessageSender.user,
        text: text,
        createdAt: DateTime.now(),
      );

  ConversationMessage ai(String text) => ConversationMessage(
        id: 'a-${text.hashCode}',
        sender: MessageSender.ai,
        text: text,
        createdAt: DateTime.now(),
        source: 'gemini',
      );

  const job = ScenarioItem(
    title: 'Job Interview',
    description: 'Practice',
    meta: '10 min',
    iconAsset: AppAssets.briefcaseBusiness,
  );
  const travel = ScenarioItem(
    title: 'Travel',
    description: 'Practice',
    meta: '10 min',
    iconAsset: AppAssets.plane,
  );

  group('Gemini history reconstruction', () {
    test('rebuilds prior turns and excludes the current user message', () {
      final history = [
        ai('Welcome'),
        user('I want to book a table.'),
        ai('How many people?'),
        user('Two.'),
        ai('What day?'),
        user('Tomorrow at 7.'),
      ];
      final contents = GeminiConversationAiService.contentsFromPriorMessages(
        history,
        currentUserMessage: 'Tomorrow at 7.',
      );
      expect(contents.length, 5);
      expect(contents.last.role, 'model');
    });

    test('returns empty when there is no prior conversation', () {
      expect(
        GeminiConversationAiService.contentsFromPriorMessages(
          [user('Hello')],
          currentUserMessage: 'Hello',
        ),
        isEmpty,
      );
    });
  });

  group('fallback reliability', () {
    test('rate_limit and unavailable activate Smart Mock fallback', () async {
      for (final code in ['rate_limit', 'unavailable']) {
        final primary = _SoftFailPrimary(code);
        final fallback = JobInterviewMockConversationAiService(
          latency: Duration.zero,
        );
        final service = QuotaFallbackConversationAiService(
          primary: primary,
          fallback: fallback,
        );
        final profile = ScenarioConversationProfiles.forScenario(job);
        final reply = await service.generateReply(
          scenario: job,
          profile: profile,
          history: [
            ai(profile.openingMessage),
            user('I worked as a Flutter developer for two years.'),
          ],
          userMessage: 'I worked as a Flutter developer for two years.',
          levelLabel: 'B1 Intermediate',
        );
        expect(service.isUsingFallback, isTrue, reason: code);
        expect(primary.replyCalls, 1, reason: code);
        expect(reply.source, 'mock');
        expect(reply.sender, MessageSender.ai);
        expect(fallback.sessionContext.yearsExperience, 2);

        final second = await service.generateReply(
          scenario: job,
          profile: profile,
          history: const [],
          userMessage: 'hh',
          levelLabel: 'B1 Intermediate',
        );
        expect(primary.replyCalls, 1, reason: 'no second primary call for $code');
        expect(second.text.toLowerCase(), contains('understand'));
      }
    });

    test('mid-session fallback hydrates prior Travel facts once', () async {
      final primary = _SoftFailPrimary('quota_exceeded');
      final fallback = TravelMockConversationAiService(latency: Duration.zero);
      final service = QuotaFallbackConversationAiService(
        primary: primary,
        fallback: fallback,
      );
      final profile = ScenarioConversationProfiles.forScenario(travel);
      final history = [
        ai(profile.openingMessage),
        user('I want to go to London.'),
        ai('When will you travel?'),
        user('I need book hotel.'),
      ];

      final reply = await service.generateReply(
        scenario: travel,
        profile: profile,
        history: history,
        userMessage: 'I need book hotel.',
        levelLabel: 'B1 Intermediate',
      );

      expect(service.isUsingFallback, isTrue);
      expect(fallback.sessionContext.destination?.toLowerCase(), 'london');
      expect(reply.text.toLowerCase(), anyOf(contains('hotel'), contains('room')));
      expect(reply.text.toLowerCase(), isNot(contains('welcome!')));
    });
  });

  group('hydration idempotency', () {
    test('hydrateFromHistory replaces state instead of stacking turns', () {
      final mock = ScenarioSmartMockResolver.forScenario(job)
          as JobInterviewMockConversationAiService;
      final messages = [
        user('I worked as a Flutter developer for two years.'),
        ai('Tell me more.'),
      ];
      mock.hydrateFromHistory(messages);
      final turnsAfterFirst = mock.sessionContext.turnCount;
      mock.hydrateFromHistory(messages);
      expect(mock.sessionContext.turnCount, turnsAfterFirst);
      expect(mock.sessionContext.yearsExperience, 2);
      expect(mock.sessionContext.skills, contains('flutter'));
    });
  });

  group('evaluation fairness + grammar grounding', () {
    final eval = MockConversationEvaluationService(latency: Duration.zero);

    test('curly-apostrophe mock clarifications count as AI misunderstandings', () {
      expect(
        MockConversationEvaluationService.countAiMisunderstandings([
          user('I need book hotel near the airport please.'),
          ai("I didn’t quite understand that. Could you tell me a little more?"),
        ]),
        1,
      );
    });

    test('grounds need-to and looking grammar fixes in exact user text', () async {
      final restaurant = const ScenarioItem(
        title: 'Restaurant',
        description: 'x',
        meta: 'y',
        iconAsset: AppAssets.utensils,
      );
      final profile = ScenarioConversationProfiles.forScenario(restaurant);
      final travelProfile = ScenarioConversationProfiles.forScenario(travel);
      final travelEval = await eval.evaluate(
        scenario: travel,
        profile: travelProfile,
        levelLabel: 'B1 Intermediate',
        levelCode: 'B1',
        messages: [
          user('I need book hotel for two nights please.', id: 'need-1'),
          user('I looking for a quiet room near the station.', id: 'look-1'),
        ],
      );
      expect(
        travelEval.corrections.any((c) => c.ruleId == 'grammar:need_to_verb'),
        isTrue,
      );
      expect(
        travelEval.corrections.any((c) => c.ruleId == 'grammar:looking_continuous'),
        isTrue,
      );
      expect(
        travelEval.corrections
            .where((c) => c.ruleId == 'grammar:need_to_verb')
            .first
            .sourceMessageId,
        'need-1',
      );
      expect(profile.scenarioKey, isNot(travelProfile.scenarioKey));
      expect(restaurant.title, isNot(travel.title));
    });
  });
}
