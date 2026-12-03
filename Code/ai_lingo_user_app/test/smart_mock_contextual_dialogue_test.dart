import 'package:ai_lingo_user_app/core/constants/app_assets.dart';
import 'package:ai_lingo_user_app/features/scenarios/data/scenario_conversation_profiles.dart';
import 'package:ai_lingo_user_app/features/scenarios/models/scenario_models.dart';
import 'package:ai_lingo_user_app/features/scenarios/services/daily_conversations_mock/daily_conversations_mock_conversation_ai_service.dart';
import 'package:ai_lingo_user_app/features/scenarios/services/job_interview_mock/job_interview_mock_conversation_ai_service.dart';
import 'package:ai_lingo_user_app/features/scenarios/services/meeting_new_people_mock/meeting_new_people_mock_conversation_ai_service.dart';
import 'package:ai_lingo_user_app/features/scenarios/services/restaurant_mock/restaurant_mock_conversation_ai_service.dart';
import 'package:ai_lingo_user_app/features/scenarios/services/shopping_mock/shopping_mock_conversation_ai_service.dart';
import 'package:ai_lingo_user_app/features/scenarios/services/smart_mock_shared/smart_mock_dialogue.dart';
import 'package:ai_lingo_user_app/features/scenarios/services/travel_mock/travel_mock_conversation_ai_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('SmartMockDialogue polarity', () {
    test('detects affirmatives and negatives', () {
      expect(SmartMockDialogue.isAffirmative('yes'), isTrue);
      expect(SmartMockDialogue.isAffirmative('Yeah!'), isTrue);
      expect(SmartMockDialogue.isAffirmative('sure'), isTrue);
      expect(SmartMockDialogue.isAffirmative('sounds good'), isTrue);
      expect(SmartMockDialogue.isNegative('no'), isTrue);
      expect(SmartMockDialogue.isNegative('no thanks'), isTrue);
      expect(SmartMockDialogue.isNegative('not really'), isTrue);
      expect(SmartMockDialogue.polarityOf('maybe later'), SmartMockPolarity.maybe);
    });

    test('matches cooking style choices', () {
      expect(SmartMockDialogue.matchChoice('grilled please', const ['grilled', 'fried']), 'grilled');
      expect(SmartMockDialogue.matchChoice('fried', const ['grilled', 'fried']), 'fried');
    });
  });

  group('Restaurant contextual yes/no', () {
    const restaurant = ScenarioItem(
      title: 'Restaurant',
      description: 'Order with confidence',
      meta: '8 min · Everyday',
      iconAsset: AppAssets.utensils,
    );
    final profile = ScenarioConversationProfiles.forScenario(restaurant);

    Future<String> turn(
      RestaurantMockConversationAiService service,
      String message,
    ) async {
      final reply = await service.generateReply(
        scenario: restaurant,
        profile: profile,
        history: const [],
        userMessage: message,
        levelLabel: 'B1 Intermediate',
      );
      return reply.text;
    }

    test('screenshot flow: fish → yes → dish suggestion → grilled', () async {
      final service = RestaurantMockConversationAiService(latency: Duration.zero);

      final ask = await turn(service, 'i want fish');
      expect(ask.toLowerCase(), contains('suggest'));
      expect(ask.toLowerCase(), contains('fish'));
      expect(service.sessionContext.pendingQuestion?.id, 'suggest_dish');

      final yesReply = await turn(service, 'yes');
      expect(yesReply.toLowerCase(), isNot(contains("didn't catch")));
      expect(yesReply.toLowerCase(), isNot(contains('did not understand')));
      expect(yesReply.toLowerCase(), contains('salmon'));
      expect(yesReply.toLowerCase(), anyOf(contains('grilled'), contains('fried')));
      expect(service.sessionContext.pendingQuestion?.id, 'cooking_style');

      final grilled = await turn(service, 'grilled');
      expect(grilled.toLowerCase(), isNot(contains("didn't catch")));
      expect(service.sessionContext.preferredCookingStyle, 'grilled');
      expect(grilled.toLowerCase(), contains('grilled'));
    });

    test('sure affirms dish suggestion; no thanks rejects it', () async {
      final yesService =
          RestaurantMockConversationAiService(latency: Duration.zero);
      await turn(yesService, 'I want chicken');
      final sure = await turn(yesService, 'sure');
      expect(sure.toLowerCase(), contains('chicken'));
      expect(sure.toLowerCase(), isNot(contains("didn't catch")));

      final noService =
          RestaurantMockConversationAiService(latency: Duration.zero);
      await turn(noService, 'I want pizza');
      final rejected = await turn(noService, 'no thanks');
      expect(rejected.toLowerCase(), anyOf(contains('instead'), contains('prefer')));
      expect(noService.sessionContext.rejectedSuggestions, contains('pizza'));
    });

    test('sessions do not share pending context', () async {
      final a = RestaurantMockConversationAiService(latency: Duration.zero);
      final b = RestaurantMockConversationAiService(latency: Duration.zero);
      await turn(a, 'i want fish');
      expect(a.sessionContext.pendingQuestion?.id, 'suggest_dish');
      expect(b.sessionContext.pendingQuestion, isNull);
    });

    test('pending question resolves only once', () async {
      final service = RestaurantMockConversationAiService(latency: Duration.zero);
      await turn(service, 'i want fish');
      await turn(service, 'yes');
      expect(service.sessionContext.lastResolvedPending?.id, 'suggest_dish');
      expect(service.sessionContext.pendingQuestion?.id, isNot('suggest_dish'));
      final again = await turn(service, 'yes');
      // Second yes answers cooking_style (or continues), not re-suggest from scratch.
      expect(again.toLowerCase(), isNot(contains("didn't catch")));
    });
  });

  group('Travel contextual yes/no', () {
    const scenario = ScenarioItem(
      title: 'Travel',
      description: 'Practice travel conversations',
      meta: '10 min · Travel',
      iconAsset: AppAssets.plane,
    );
    final profile = ScenarioConversationProfiles.forScenario(scenario);

    test('hotel need yes continues with hotel practice', () async {
      final service = TravelMockConversationAiService(latency: Duration.zero);
      await service.generateReply(
        scenario: scenario,
        profile: profile,
        history: const [],
        userMessage: 'I want to go to London',
      );
      // Drive toward hotel preference if generator asks.
      service.sessionContext.setPending(
        const SmartMockPendingQuestion(
          id: 'hotel_need',
          expected: SmartMockExpectedAnswer.yesNo,
          entityHint: 'London',
        ),
      );
      service.sessionContext.destination = 'London';

      final reply = await service.generateReply(
        scenario: scenario,
        profile: profile,
        history: const [],
        userMessage: 'yes',
      );
      expect(reply.text.toLowerCase(), isNot(contains("didn't quite understand")));
      expect(reply.text.toLowerCase(), anyOf(contains('hotel'), contains('london')));
    });
  });

  group('Shopping contextual yes/no', () {
    const scenario = ScenarioItem(
      title: 'Shopping',
      description: 'Practice shopping conversations',
      meta: '8 min · Everyday',
      iconAsset: AppAssets.shoppingBag,
    );
    final profile = ScenarioConversationProfiles.forScenario(scenario);

    test('yes to product options continues size/color flow', () async {
      final service = ShoppingMockConversationAiService(latency: Duration.zero);
      await service.generateReply(
        scenario: scenario,
        profile: profile,
        history: const [],
        userMessage: 'I want a laptop',
      );
      if (service.sessionContext.pendingQuestion?.id != 'product_options') {
        service.sessionContext.setPending(
          const SmartMockPendingQuestion(
            id: 'product_options',
            expected: SmartMockExpectedAnswer.yesNo,
            entityHint: 'laptop',
          ),
        );
      }
      final reply = await service.generateReply(
        scenario: scenario,
        profile: profile,
        history: const [],
        userMessage: 'yes',
      );
      expect(reply.text.toLowerCase(), isNot(contains("didn't quite understand")));
      expect(
        reply.text.toLowerCase(),
        anyOf(contains('size'), contains('color'), contains('laptop'), contains('option')),
      );
    });
  });

  group('Job Interview contextual yes/no', () {
    const scenario = ScenarioItem(
      title: 'Job Interview',
      description: 'Practice interview answers',
      meta: '12 min · Professional',
      iconAsset: AppAssets.briefcaseBusiness,
    );
    final profile = ScenarioConversationProfiles.forScenario(scenario);

    test('yes after skill confirm asks for example / duration', () async {
      final service =
          JobInterviewMockConversationAiService(latency: Duration.zero);
      await service.generateReply(
        scenario: scenario,
        profile: profile,
        history: const [],
        userMessage: 'I have experience with Flutter',
      );
      expect(
        service.sessionContext.pendingQuestion?.id,
        anyOf('skill_confirm', isNull),
      );
      if (service.sessionContext.pendingQuestion == null) {
        service.sessionContext.setPending(
          const SmartMockPendingQuestion(
            id: 'skill_confirm',
            expected: SmartMockExpectedAnswer.yesNo,
            entityHint: 'flutter',
          ),
        );
      }
      final reply = await service.generateReply(
        scenario: scenario,
        profile: profile,
        history: const [],
        userMessage: 'yes',
      );
      expect(reply.text.toLowerCase(), isNot(contains('did not understand')));
      expect(
        reply.text.toLowerCase(),
        anyOf(
          contains('how long'),
          contains('example'),
          contains('flutter'),
          contains('used'),
          contains('great'),
        ),
      );
    });
  });

  group('Daily Conversations contextual yes/no', () {
    const scenario = ScenarioItem(
      title: 'Daily Conversations',
      description: 'Everyday chat practice',
      meta: '8 min · Everyday',
      iconAsset: AppAssets.coffee,
    );
    final profile = ScenarioConversationProfiles.forScenario(scenario);

    test('yes after like-work question continues naturally', () async {
      final service =
          DailyConversationsMockConversationAiService(latency: Duration.zero);
      await service.generateReply(
        scenario: scenario,
        profile: profile,
        history: const [],
        userMessage: 'I work as a teacher',
      );
      service.sessionContext.setPending(
        const SmartMockPendingQuestion(
          id: 'like_work_study',
          expected: SmartMockExpectedAnswer.yesNo,
        ),
      );
      final reply = await service.generateReply(
        scenario: scenario,
        profile: profile,
        history: const [],
        userMessage: 'yes',
      );
      expect(reply.text.toLowerCase(), isNot(contains('say that again')));
      expect(reply.text.toLowerCase(), isNot(isEmpty));
    });
  });

  group('Meeting New People contextual yes/no', () {
    const scenario = ScenarioItem(
      title: 'Meeting New People',
      description: 'Social introductions',
      meta: '8 min · Social',
      iconAsset: AppAssets.usersRoundIcon,
    );
    final profile = ScenarioConversationProfiles.forScenario(scenario);

    test('yes after activity frequency follow-up continues', () async {
      final service =
          MeetingNewPeopleMockConversationAiService(latency: Duration.zero);
      await service.generateReply(
        scenario: scenario,
        profile: profile,
        history: const [],
        userMessage: 'I like going to parties',
      );
      service.sessionContext.setPending(
        const SmartMockPendingQuestion(
          id: 'activity_frequency',
          expected: SmartMockExpectedAnswer.yesNo,
        ),
      );
      final reply = await service.generateReply(
        scenario: scenario,
        profile: profile,
        history: const [],
        userMessage: 'yes',
      );
      expect(reply.text.toLowerCase(), isNot(contains('tell me a little more')));
      expect(
        reply.text.toLowerCase(),
        anyOf(contains('enjoy'), contains('great'), contains('what'), contains('often')),
      );
    });
  });
}
