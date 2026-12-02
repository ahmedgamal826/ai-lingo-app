import 'package:ai_lingo_user_app/core/constants/app_assets.dart';
import 'package:ai_lingo_user_app/features/scenarios/data/scenario_conversation_profiles.dart';
import 'package:ai_lingo_user_app/features/scenarios/models/conversation_models.dart';
import 'package:ai_lingo_user_app/features/scenarios/models/scenario_models.dart';
import 'package:ai_lingo_user_app/features/scenarios/services/mock_conversation_evaluation_service.dart';
import 'package:ai_lingo_user_app/features/scenarios/services/restaurant_mock/restaurant_entity_extractor.dart';
import 'package:ai_lingo_user_app/features/scenarios/services/restaurant_mock/restaurant_intent_detector.dart';
import 'package:ai_lingo_user_app/features/scenarios/services/restaurant_mock/restaurant_intents.dart';
import 'package:ai_lingo_user_app/features/scenarios/services/restaurant_mock/restaurant_mock_conversation_ai_service.dart';
import 'package:ai_lingo_user_app/features/scenarios/services/restaurant_mock/restaurant_session_context.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const restaurant = ScenarioItem(
    title: 'Restaurant',
    description: 'Order with confidence',
    meta: '8 min · Everyday',
    iconAsset: AppAssets.utensils,
  );
  final profile = ScenarioConversationProfiles.forScenario(restaurant);
  const extractor = RestaurantEntityExtractor();
  const detector = RestaurantIntentDetector();
  const b1 = 'B1 Intermediate';

  RestaurantIntent intentOf(String message, [RestaurantSessionContext? ctx]) {
    final context = ctx ?? RestaurantSessionContext();
    final entities = extractor.extract(message);
    return detector.detect(
      rawMessage: message,
      entities: entities,
      context: context,
    );
  }

  Future<ConversationMessage> reply(
    RestaurantMockConversationAiService service,
    String userMessage,
  ) {
    return service.generateReply(
      scenario: restaurant,
      profile: profile,
      history: const [],
      userMessage: userMessage,
      levelLabel: b1,
    );
  }

  bool inventsLiveAvailability(String text) {
    final lower = text.toLowerCase();
    return lower.contains('we have fresh') ||
        lower.contains('in stock') ||
        lower.contains('available tonight') ||
        lower.contains('on the menu tonight') ||
        RegExp(r'\bwe (currently )?serve\b').hasMatch(lower) &&
            lower.contains('confirmed');
  }

  group('food preference understanding', () {
    test('1. I want eat meat is food preference, not unknown', () {
      expect(
        intentOf('i want eat meat'),
        RestaurantIntent.foodRecommendation,
      );
      expect(extractor.extract('i want eat meat').foods, contains('meat'));
    });

    test('2. I want to eat meat is understood', () {
      expect(
        intentOf('I want to eat meat'),
        RestaurantIntent.foodRecommendation,
      );
    });

    test('3. I prefer beef is understood', () {
      expect(intentOf('I prefer beef'), RestaurantIntent.foodRecommendation);
      expect(extractor.extract('I prefer beef').foods, contains('beef'));
    });

    test('4. Do you have meat dishes? is a menu question', () {
      expect(
        intentOf('Do you have meat dishes?'),
        RestaurantIntent.menuInquiry,
      );
    });

    test('5. I don\'t eat meat is dietary restriction', () {
      expect(
        intentOf("I don't eat meat"),
        RestaurantIntent.dietaryRestriction,
      );
      expect(
        extractor.extract("I don't eat meat").dietaryPreferences,
        contains('no meat'),
      );
    });

    test('6. I am vegetarian is understood', () {
      expect(intentOf('I am vegetarian'), RestaurantIntent.dietaryRestriction);
    });

    test('7. I want chicken is understood', () {
      expect(intentOf('I want chicken'), RestaurantIntent.foodRecommendation);
      expect(extractor.extract('I want chicken').foods, contains('chicken'));
    });

    test('8. Short contextual answers like beef work mid-flow', () async {
      final service = RestaurantMockConversationAiService(latency: Duration.zero);
      await reply(service, 'I want to book a table.');
      await reply(service, '6');
      final meat = await reply(service, 'i want eat meat');
      expect(meat.text.toLowerCase(), anyOf(contains('beef'), contains('chicken')));
      expect(service.sessionContext.mentionedFoods, contains('meat'));
      expect(service.sessionContext.guestCount, 6);

      final beef = await reply(service, 'beef');
      expect(
        service.sessionContext.mentionedFoods,
        containsAll(['meat', 'beef']),
      );
      expect(beef.text.toLowerCase(), contains('beef'));
      expect(beef.text.toLowerCase(), isNot(contains('welcome to')));
    });

    test('9. Low-signal input remains clarification', () async {
      final service = RestaurantMockConversationAiService(latency: Duration.zero);
      for (final noise in ['hh', 'ggcv', '???', '...']) {
        final response = await reply(service, noise);
        expect(
          response.text.toLowerCase(),
          anyOf(contains('sorry'), contains('catch'), contains('again')),
          reason: 'noise=$noise',
        );
      }
    });

    test('10. Engine does not invent menu availability', () async {
      final service = RestaurantMockConversationAiService(latency: Duration.zero);
      final meat = await reply(service, 'I want eat meat');
      final menu = await reply(service, 'Do you have meat dishes?');
      final prefer = await reply(service, 'I prefer fish');
      for (final text in [meat.text, menu.text, prefer.text]) {
        expect(inventsLiveAvailability(text), isFalse, reason: text);
      }
    });

    test('11. Food preference is stored in RestaurantSessionContext', () async {
      final service = RestaurantMockConversationAiService(latency: Duration.zero);
      await reply(service, 'I want seafood');
      expect(service.sessionContext.mentionedFoods, contains('seafood'));

      await reply(service, 'I am vegetarian');
      expect(service.sessionContext.dietaryPreferences, contains('vegetarian'));
    });

    test('16. Existing reservation flow continues working', () async {
      final service = RestaurantMockConversationAiService(latency: Duration.zero);
      await reply(service, 'I want to book a table.');
      await reply(service, '4');
      final done = await reply(service, 'Tomorrow at 7 pm');
      expect(service.sessionContext.hasCompleteReservationDraft, isTrue);
      expect(done.text.toLowerCase(), contains('practice'));
      expect(done.sender, MessageSender.ai);
    });

    test('17. No duplicate messages are generated for food preference', () async {
      final service = RestaurantMockConversationAiService(latency: Duration.zero);
      await reply(service, 'I want to book a table.');
      await reply(service, '2');
      final first = await reply(service, 'I want eat meat');
      final second = await reply(service, 'I want eat meat');
      expect(first.id == second.id, isFalse);
      expect(first.text, isNotEmpty);
      expect(second.text, isNotEmpty);
    });

    test('preserves reservation while noting food preference', () async {
      final service = RestaurantMockConversationAiService(latency: Duration.zero);
      await reply(service, 'I want to book a table.');
      await reply(service, '6');
      final food = await reply(service, 'i want eat meat');
      expect(service.sessionContext.guestCount, 6);
      expect(service.sessionContext.topic, RestaurantTopic.reservation);
      expect(
        food.text.toLowerCase(),
        anyOf(contains('day'), contains('time'), contains('beef')),
      );
      expect(food.text.toLowerCase(), isNot(contains('welcome to olive')));
    });
  });

  group('evaluation fairness', () {
    final eval = MockConversationEvaluationService(latency: Duration.zero);

    ConversationMessage user(String text, {String id = 'u'}) =>
        ConversationMessage(
          id: id,
          sender: MessageSender.user,
          text: text,
          createdAt: DateTime.now(),
        );

    ConversationMessage ai(String text) => ConversationMessage(
          id: 'a-${text.hashCode}',
          sender: MessageSender.ai,
          text: text,
          createdAt: DateTime.now(),
          source: 'mock',
        );

    test('12. AI misunderstanding does not reduce grammar score', () async {
      final withMisunderstanding = await eval.evaluate(
        scenario: restaurant,
        profile: profile,
        levelLabel: b1,
        levelCode: 'B1',
        messages: [
          ai('Welcome'),
          user('I want to book a table for two people tonight.', id: 'u1'),
          ai("Sorry — I didn't catch that. Could you say it another way?"),
          user('I prefer chicken with salad please.', id: 'u2'),
          ai('Got it.'),
        ],
      );
      final withoutMisunderstanding = await eval.evaluate(
        scenario: restaurant,
        profile: profile,
        levelLabel: b1,
        levelCode: 'B1',
        messages: [
          ai('Welcome'),
          user('I want to book a table for two people tonight.', id: 'u1'),
          ai('How many people?'),
          user('I prefer chicken with salad please.', id: 'u2'),
          ai('Got it.'),
        ],
      );

      final gWith = withMisunderstanding.categoryScores
          .firstWhere((c) => c.label == 'Grammar')
          .score;
      final gWithout = withoutMisunderstanding.categoryScores
          .firstWhere((c) => c.label == 'Grammar')
          .score;
      expect(gWith, isNotNull);
      expect(gWithout, isNotNull);
      expect(gWith, gWithout);
    });

    test('13. Optional politeness suggestions do not reduce Grammar', () async {
      final evaluation = await eval.evaluate(
        scenario: restaurant,
        profile: profile,
        levelLabel: b1,
        levelCode: 'B1',
        messages: [
          user('I want a table for two people tonight please.', id: 'u1'),
          user('I want the bill please now.', id: 'u2'),
        ],
      );
      final grammar = evaluation.categoryScores
          .firstWhere((c) => c.label == 'Grammar')
          .score;
      expect(grammar, isNotNull);
      expect(
        evaluation.corrections.any((c) => c.badgeLabel.contains('STYLE')),
        isTrue,
      );
      expect(
        evaluation.corrections
            .where((c) => c.kind == EvaluationFindingKind.grammar)
            .length,
        0,
      );
      // Style-only findings must not drag Grammar below the evidence floor.
      expect(grammar! >= 70, isTrue);
    });

    test('14. Grammar corrections are grounded in exact user messages', () async {
      final evaluation = await eval.evaluate(
        scenario: restaurant,
        profile: profile,
        levelLabel: b1,
        levelCode: 'B1',
        messages: [
          user('I want eat meat with salad please.', id: 'meat-1'),
          user('I want to book a table for two people.', id: 'book-1'),
        ],
      );
      final grammarHits = evaluation.corrections
          .where((c) => c.ruleId == 'grammar:want_to_verb')
          .toList();
      expect(grammarHits, isNotEmpty);
      expect(grammarHits.first.originalText, 'I want eat meat with salad please.');
      expect(
        grammarHits.first.correctedText.toLowerCase(),
        contains('want to eat'),
      );
      expect(grammarHits.first.sourceMessageId, 'meat-1');
    });

    test('15. Conversation scoring considers AI understanding failures', () async {
      expect(
        MockConversationEvaluationService.countAiMisunderstandings([
          user('I want eat meat with rice please.'),
          ai("Sorry — I didn't catch that. Could you say it another way?"),
        ]),
        1,
      );

      final unfairPast = await eval.evaluate(
        scenario: restaurant,
        profile: profile,
        levelLabel: b1,
        levelCode: 'B1',
        messages: [
          ai('Welcome'),
          user('rtyry', id: 'noise'),
          ai("Sorry — I didn't catch that. Could you say it another way?"),
          user('hello', id: 'hi'),
          ai('Hi there!'),
          user('I want to book a table for dinner tonight.', id: 'book'),
          ai('How many people?'),
          user('6', id: 'size'),
          ai('What day and time?'),
          user('i want eat meat with salad.', id: 'food'),
          ai("Sorry — I didn't catch that. Could you say it another way?"),
        ],
      );

      final conversation = unfairPast.categoryScores
          .firstWhere((c) => c.label == 'Conversation')
          .score;
      expect(conversation, isNotNull);
      // Meaningful turns + misunderstanding credit should not collapse to ~36.
      expect(conversation! >= 50, isTrue);
      expect(
        unfairPast.coachFeedback.toLowerCase(),
        anyOf(
          contains('partner clarifications'),
          contains('grammar'),
        ),
      );
    });

    test('short numeric party-size answers are not gibberish', () {
      expect(MockConversationEvaluationService.isGibberish('6'), isFalse);
      expect(MockConversationEvaluationService.isMeaningfulText('6'), isTrue);
      expect(MockConversationEvaluationService.isGibberish('rtyry'), isTrue);
    });
  });
}
