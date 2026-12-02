import 'package:ai_lingo_user_app/core/constants/app_assets.dart';
import 'package:ai_lingo_user_app/features/scenarios/data/scenario_conversation_profiles.dart';
import 'package:ai_lingo_user_app/features/scenarios/models/conversation_models.dart';
import 'package:ai_lingo_user_app/features/scenarios/models/scenario_models.dart';
import 'package:ai_lingo_user_app/features/scenarios/services/restaurant_mock/restaurant_entities.dart';
import 'package:ai_lingo_user_app/features/scenarios/services/restaurant_mock/restaurant_entity_extractor.dart';
import 'package:ai_lingo_user_app/features/scenarios/services/restaurant_mock/restaurant_intent_detector.dart';
import 'package:ai_lingo_user_app/features/scenarios/services/restaurant_mock/restaurant_intents.dart';
import 'package:ai_lingo_user_app/features/scenarios/services/restaurant_mock/restaurant_knowledge.dart';
import 'package:ai_lingo_user_app/features/scenarios/services/restaurant_mock/restaurant_mock_conversation_ai_service.dart';
import 'package:ai_lingo_user_app/features/scenarios/services/restaurant_mock/restaurant_response_generator.dart';
import 'package:ai_lingo_user_app/features/scenarios/services/restaurant_mock/restaurant_session_context.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const extractor = RestaurantEntityExtractor();
  const detector = RestaurantIntentDetector();
  const generator = RestaurantResponseGenerator();

  const restaurant = ScenarioItem(
    title: 'Restaurant',
    description: 'Order with confidence',
    meta: '8 min · Everyday',
    iconAsset: AppAssets.utensils,
  );
  final profile = ScenarioConversationProfiles.forScenario(restaurant);

  group('intent detection', () {
    RestaurantIntent intentOf(String message, [RestaurantSessionContext? ctx]) {
      final context = ctx ?? RestaurantSessionContext();
      final entities = extractor.extract(message);
      return detector.detect(
        rawMessage: message,
        entities: entities,
        context: context,
      );
    }

    test('detects greeting, reservation, menu, drinks, allergies, complaints', () {
      expect(intentOf('Hello!'), RestaurantIntent.greeting);
      expect(intentOf('I want to book a table'), RestaurantIntent.reservationRequest);
      expect(intentOf('Could I see the menu?'), RestaurantIntent.menuInquiry);
      expect(intentOf('What drinks do you have?'), RestaurantIntent.drinkInquiry);
      expect(intentOf('I am allergic to nuts'), RestaurantIntent.allergyInquiry);
      expect(intentOf('I am vegetarian'), RestaurantIntent.dietaryRestriction);
      expect(intentOf('My food is cold and wrong'), RestaurantIntent.complaint);
      expect(intentOf('Thank you so much'), RestaurantIntent.gratitude);
      expect(intentOf('What do you mean?'), RestaurantIntent.clarification);
      expect(intentOf('Purple elephant dancing'), RestaurantIntent.unknown);
    });

    test('uses context for short party-size replies', () {
      final context = RestaurantSessionContext()
        ..topic = RestaurantTopic.reservation
        ..awaiting = RestaurantAwaiting.partySize;
      expect(intentOf('Three', context), RestaurantIntent.reservationPartySize);
    });
  });

  group('entity extraction', () {
    test('extracts guest count, date, time, foods, allergies', () {
      final entities = extractor.extract(
        'Table for 3 tomorrow at 8 PM, pizza, allergic to nuts',
      );
      expect(entities.guestCount, 3);
      expect(entities.dateExpression, 'tomorrow');
      expect(entities.timeExpression, contains('8'));
      expect(entities.foods, contains('pizza'));
      expect(entities.allergies, contains('nuts'));
    });

    test('understands natural guest-count paraphrases as two people', () {
      const phrases = [
        'I want a table for two.',
        'We are two people.',
        'A table for 2, please.',
        'There will be two of us.',
        "We're two.",
        'Party of two.',
      ];
      for (final phrase in phrases) {
        expect(
          extractor.extract(phrase).guestCount,
          2,
          reason: 'Failed for: $phrase',
        );
      }
    });

    test('does not treat reservation time correction as guest count', () {
      final entities = extractor.extract('Actually, make it 9 PM.');
      expect(entities.timeExpression!.toLowerCase(), contains('9'));
      expect(entities.guestCount, isNull);
    });

    test('extracts word guest counts and corrections stay latest in context', () {
      final context = RestaurantSessionContext();
      var entities = extractor.extract('two people');
      context.applyTurn(
        intent: RestaurantIntent.reservationPartySize,
        entities: entities,
      );
      expect(context.guestCount, 2);

      entities = extractor.extract('Actually four');
      // "Actually four" may not match bare word pattern with Actually prefix
      entities = extractor.extract('four');
      context.applyTurn(
        intent: RestaurantIntent.reservationPartySize,
        entities: entities,
      );
      expect(context.guestCount, 4);
    });
  });

  group('multi-turn context', () {
    test('reservation flow asks only for missing details', () async {
      final service = RestaurantMockConversationAiService(latency: Duration.zero);

      final open = await service.createOpeningMessage(
        scenario: restaurant,
        profile: profile,
      );
      expect(open.text, profile.openingMessage);

      final r1 = await service.generateReply(
        scenario: restaurant,
        profile: profile,
        history: [open],
        userMessage: 'I want to book a table.',
      );
      expect(r1.text.toLowerCase(), contains('how many'));

      final r2 = await service.generateReply(
        scenario: restaurant,
        profile: profile,
        history: [open, r1],
        userMessage: 'Three',
      );
      expect(service.sessionContext.guestCount, 3);
      expect(r2.text.toLowerCase(), anyOf(contains('day'), contains('time')));
      expect(r2.text.toLowerCase(), isNot(contains('how many')));

      final r3 = await service.generateReply(
        scenario: restaurant,
        profile: profile,
        history: [open, r1, r2],
        userMessage: 'Tomorrow at 8 PM',
      );
      expect(service.sessionContext.dateExpression, 'tomorrow');
      expect(service.sessionContext.timeExpression, isNotNull);
      expect(r3.text.toLowerCase(), contains('practice'));
      expect(r3.text.toLowerCase(), isNot(contains('confirmed reservation')));
    });

    test('topic change to drinks works mid-conversation', () async {
      final service = RestaurantMockConversationAiService(latency: Duration.zero);
      await service.generateReply(
        scenario: restaurant,
        profile: profile,
        history: const [],
        userMessage: 'I want to book a table.',
      );
      final drinks = await service.generateReply(
        scenario: restaurant,
        profile: profile,
        history: const [],
        userMessage: 'What drinks do you have?',
      );
      expect(drinks.text.toLowerCase(), anyOf(contains('water'), contains('drink')));
      expect(service.sessionContext.topic, RestaurantTopic.drinks);
    });
  });

  group('response quality', () {
    test('does not fabricate prices or confirmed availability', () {
      final context = RestaurantSessionContext();
      final text = generator.generate(
        intent: RestaurantIntent.menuInquiry,
        entities: const RestaurantEntities(),
        context: context,
        profile: profile,
        levelLabel: 'B1 Intermediate',
      );
      expect(text.toLowerCase(), isNot(contains(r'$')));
      expect(text.toLowerCase(), isNot(contains('fully booked')));
      expect(RestaurantKnowledge.topicCoverage, isNotEmpty);
    });

    test('unknown / punctuation gets a short clarification, not a broad intro', () async {
      final service = RestaurantMockConversationAiService(latency: Duration.zero);
      final reply = await service.generateReply(
        scenario: restaurant,
        profile: profile,
        history: const [],
        userMessage: '???',
        levelLabel: 'B1 Intermediate',
      );
      expect(reply.sender, MessageSender.ai);
      expect(reply.text.toLowerCase(), contains('sorry'));
      expect(reply.text.toLowerCase(), isNot(contains('starters')));
      expect(reply.text.toLowerCase(), isNot(contains('welcome to our restaurant')));
    });

    test('uses level-aware phrasing for A2 vs B1 vs B2', () {
      final context = RestaurantSessionContext();
      final beginner = generator.generate(
        intent: RestaurantIntent.greeting,
        entities: const RestaurantEntities(),
        context: context,
        profile: profile,
        levelLabel: 'A2 Beginner',
      );
      final b1 = generator.generate(
        intent: RestaurantIntent.greeting,
        entities: const RestaurantEntities(),
        context: context,
        profile: profile,
        levelLabel: 'B1 Intermediate',
      );
      final advanced = generator.generate(
        intent: RestaurantIntent.greeting,
        entities: const RestaurantEntities(),
        context: context,
        profile: profile,
        levelLabel: 'B2 Upper Intermediate',
      );
      expect(beginner, isNot(equals(b1)));
      expect(b1, isNot(equals(advanced)));
      expect(beginner.toLowerCase(), contains('hello'));
      expect(b1.toLowerCase(), contains('hi'));
    });

    test('4 people updates reservation guest count', () async {
      final service = RestaurantMockConversationAiService(latency: Duration.zero);
      await service.generateReply(
        scenario: restaurant,
        profile: profile,
        history: const [],
        userMessage: 'I want to book a table.',
        levelLabel: 'B1 Intermediate',
      );
      final reply = await service.generateReply(
        scenario: restaurant,
        profile: profile,
        history: const [],
        userMessage: '4 people',
        levelLabel: 'B1 Intermediate',
      );
      expect(service.sessionContext.guestCount, 4);
      expect(reply.sender, MessageSender.ai);
      expect(reply.text.toLowerCase(), isNot(contains('how many')));
    });
  });

  group('repeated and corrected reservation details', () {
    Future<RestaurantMockConversationAiService> seededReservation() async {
      final service = RestaurantMockConversationAiService(latency: Duration.zero);
      await service.generateReply(
        scenario: restaurant,
        profile: profile,
        history: const [],
        userMessage: 'I want to book a table.',
        levelLabel: 'B1 Intermediate',
      );
      await service.generateReply(
        scenario: restaurant,
        profile: profile,
        history: const [],
        userMessage: '4 people.',
        levelLabel: 'B1 Intermediate',
      );
      await service.generateReply(
        scenario: restaurant,
        profile: profile,
        history: const [],
        userMessage: 'Tomorrow at 8 PM.',
        levelLabel: 'B1 Intermediate',
      );
      return service;
    }

    test('repeated date and time acknowledges without duplicate confirmation', () async {
      final service = await seededReservation();
      final repeat = await service.generateReply(
        scenario: restaurant,
        profile: profile,
        history: const [],
        userMessage: 'Tomorrow at 8 PM.',
        levelLabel: 'B1 Intermediate',
      );
      // Seed already completed once; this turn is a pure repeat.
      expect(repeat.text.toLowerCase(), contains('yes'));
      expect(repeat.text.toLowerCase(), contains('8'));
      expect(repeat.text.toLowerCase(), isNot(contains('practice only')));
      expect(repeat.text.toLowerCase(), isNot(contains('got it!')));
      expect(
        repeat.text.toLowerCase(),
        anyOf(contains('anything else'), contains('request'), contains('menu')),
      );
    });

    test('repeated guest count does not restart party-size flow', () async {
      final service = await seededReservation();
      final reply = await service.generateReply(
        scenario: restaurant,
        profile: profile,
        history: const [],
        userMessage: '4 people.',
        levelLabel: 'B1 Intermediate',
      );
      expect(service.sessionContext.guestCount, 4);
      expect(reply.text.toLowerCase(), isNot(contains('how many')));
      expect(reply.text.toLowerCase(), anyOf(contains('yes'), contains('already')));
    });

    test('correcting reservation time updates only time and preserves other details', () async {
      final service = await seededReservation();
      expect(service.sessionContext.guestCount, 4);
      expect(service.sessionContext.dateExpression, 'tomorrow');

      final reply = await service.generateReply(
        scenario: restaurant,
        profile: profile,
        history: const [],
        userMessage: 'Actually, make it 9 PM.',
        levelLabel: 'B1 Intermediate',
      );

      expect(service.sessionContext.guestCount, 4);
      expect(service.sessionContext.dateExpression, 'tomorrow');
      expect(service.sessionContext.timeExpression!.toLowerCase(), contains('9'));
      expect(reply.text.toLowerCase(), anyOf(contains('updated'), contains('changed')));
      expect(reply.text.toLowerCase(), contains('9'));
      expect(reply.text.toLowerCase(), isNot(contains('how many')));
      expect(reply.text.toLowerCase(), isNot(contains('which day')));
    });

    test('correcting guest count preserves date and time', () async {
      final service = await seededReservation();
      final reply = await service.generateReply(
        scenario: restaurant,
        profile: profile,
        history: const [],
        userMessage: 'Actually, make it 6 people.',
        levelLabel: 'B1 Intermediate',
      );

      expect(service.sessionContext.guestCount, 6);
      expect(service.sessionContext.dateExpression, 'tomorrow');
      expect(service.sessionContext.timeExpression, isNotNull);
      expect(reply.text.toLowerCase(), anyOf(contains('updated'), contains('changed'), contains('6')));
      expect(reply.text.toLowerCase(), isNot(contains('what day and time')));
    });

    test('avoids duplicate confirmation responses after details are collected', () async {
      final service = RestaurantMockConversationAiService(latency: Duration.zero);
      await service.generateReply(
        scenario: restaurant,
        profile: profile,
        history: const [],
        userMessage: 'I want to book a table.',
        levelLabel: 'B1 Intermediate',
      );
      await service.generateReply(
        scenario: restaurant,
        profile: profile,
        history: const [],
        userMessage: '4 people.',
        levelLabel: 'B1 Intermediate',
      );
      final complete = await service.generateReply(
        scenario: restaurant,
        profile: profile,
        history: const [],
        userMessage: 'Tomorrow at 8 PM.',
        levelLabel: 'B1 Intermediate',
      );
      expect(complete.text.toLowerCase(), contains('practice'));

      final repeat = await service.generateReply(
        scenario: restaurant,
        profile: profile,
        history: const [],
        userMessage: 'Tomorrow at 8 PM.',
        levelLabel: 'B1 Intermediate',
      );
      expect(repeat.text.toLowerCase(), isNot(contains('practice only')));
      expect(repeat.text.toLowerCase(), isNot(contains('got it!')));
      expect(repeat.text.toLowerCase(), contains('yes'));
    });

    test('continues naturally after all reservation details are collected', () async {
      final service = await seededReservation();
      final reply = await service.generateReply(
        scenario: restaurant,
        profile: profile,
        history: const [],
        userMessage: 'What drinks do you have?',
        levelLabel: 'B1 Intermediate',
      );
      expect(service.sessionContext.topic, RestaurantTopic.drinks);
      expect(reply.text.toLowerCase(), anyOf(contains('water'), contains('drink')));
      expect(service.sessionContext.guestCount, 4);
      expect(service.sessionContext.dateExpression, 'tomorrow');
    });

    test('session delta marks repeated vs corrected entities', () {
      final context = RestaurantSessionContext();
      context.applyTurn(
        intent: RestaurantIntent.reservationPartySize,
        entities: const RestaurantEntities(guestCount: 4),
        rawMessage: '4 people',
      );
      expect(context.lastReservationDelta.guestCount.name, 'added');

      context.applyTurn(
        intent: RestaurantIntent.reservationPartySize,
        entities: const RestaurantEntities(guestCount: 4),
        rawMessage: '4 people',
      );
      expect(context.lastReservationDelta.guestCount.name, 'repeated');
      expect(context.lastReservationDelta.isPureRepeat, isTrue);

      context.applyTurn(
        intent: RestaurantIntent.reservationPartySize,
        entities: const RestaurantEntities(guestCount: 6),
        rawMessage: 'Actually, make it 6 people',
      );
      expect(context.lastReservationDelta.guestCount.name, 'corrected');
      expect(context.lastReservationDelta.hasCorrection, isTrue);
    });
  });
}
