import 'package:ai_lingo_user_app/core/constants/app_assets.dart';
import 'package:ai_lingo_user_app/features/scenarios/data/scenario_conversation_profiles.dart';
import 'package:ai_lingo_user_app/features/scenarios/models/conversation_models.dart';
import 'package:ai_lingo_user_app/features/scenarios/models/scenario_models.dart';
import 'package:ai_lingo_user_app/features/scenarios/services/conversation_ai_exception.dart';
import 'package:ai_lingo_user_app/features/scenarios/services/conversation_ai_service.dart';
import 'package:ai_lingo_user_app/features/scenarios/services/quota_fallback_conversation_ai_service.dart';
import 'package:ai_lingo_user_app/features/scenarios/services/restaurant_mock/restaurant_mock_conversation_ai_service.dart';
import 'package:ai_lingo_user_app/features/scenarios/services/restaurant_mock/restaurant_session_context.dart';
import 'package:ai_lingo_user_app/features/scenarios/viewmodels/conversation_cubit.dart';
import 'package:flutter_test/flutter_test.dart';

/// Comprehensive Restaurant Smart Mock regression suite after
/// repeated-information / correction-handling changes.
void main() {
  const restaurant = ScenarioItem(
    title: 'Restaurant',
    description: 'Order with confidence',
    meta: '8 min · Everyday',
    iconAsset: AppAssets.utensils,
  );
  final profile = ScenarioConversationProfiles.forScenario(restaurant);
  const b1 = 'B1 Intermediate';

  bool looksLikeFakeBooking(String text) {
    final lower = text.toLowerCase();
    return lower.contains('reservation is confirmed') ||
        lower.contains('booking is confirmed') ||
        lower.contains('confirmed your reservation') ||
        lower.contains('fully booked') ||
        lower.contains('your table is reserved');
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

  group('1. Complete reservation conversation', () {
    test('collects guests, date, and time then summarizes without fake booking', () async {
      final service = RestaurantMockConversationAiService(latency: Duration.zero);

      final open = await service.createOpeningMessage(
        scenario: restaurant,
        profile: profile,
        levelLabel: b1,
      );
      expect(open.sender, MessageSender.ai);
      expect(open.text, isNotEmpty);

      final askGuests = await reply(service, 'I want to book a table.');
      expect(askGuests.text.toLowerCase(), contains('how many'));

      final afterGuests = await reply(service, '4 people.');
      expect(service.sessionContext.guestCount, 4);
      expect(
        afterGuests.text.toLowerCase(),
        anyOf(contains('day'), contains('time')),
      );

      final complete = await reply(service, 'Tomorrow at 8 PM.');
      expect(service.sessionContext.dateExpression, 'tomorrow');
      expect(service.sessionContext.timeExpression, isNotNull);
      expect(service.sessionContext.hasCompleteReservationDraft, isTrue);
      expect(complete.text.toLowerCase(), contains('4'));
      expect(complete.text.toLowerCase(), contains('tomorrow'));
      expect(complete.text.toLowerCase(), contains('8'));
      expect(complete.text.toLowerCase(), contains('practice'));
      expect(looksLikeFakeBooking(complete.text), isFalse);
      expect(complete.sender, MessageSender.ai);
    });

    test('one-shot natural booking keeps guest count and asks only for missing info', () async {
      final service = RestaurantMockConversationAiService(latency: Duration.zero);
      final response = await reply(service, 'I want a table for two.');
      expect(service.sessionContext.guestCount, 2);
      expect(response.text.toLowerCase(), isNot(contains('how many')));
      expect(
        response.text.toLowerCase(),
        anyOf(contains('day'), contains('time'), contains('when')),
      );
    });
  });

  group('2b. Different guest-count expressions', () {
    test('maps common paraphrases to two guests and reservation topic', () async {
      const phrases = [
        'I want a table for two.',
        'We are two people.',
        'A table for 2, please.',
        'There will be two of us.',
        "We're two.",
      ];
      for (final phrase in phrases) {
        final service = RestaurantMockConversationAiService(latency: Duration.zero);
        final response = await reply(service, phrase);
        expect(service.sessionContext.guestCount, 2, reason: phrase);
        expect(
          service.sessionContext.topic,
          RestaurantTopic.reservation,
          reason: phrase,
        );
        expect(response.sender, MessageSender.ai, reason: phrase);
        expect(response.text.toLowerCase(), isNot(contains('sorry')), reason: phrase);
      }
    });
  });

  group('2. Repeating the same guest count', () {
    test('does not restart party-size clarification', () async {
      final service = RestaurantMockConversationAiService(latency: Duration.zero);
      await reply(service, 'I want to book a table.');
      await reply(service, '4 people.');
      await reply(service, 'Tomorrow at 8 PM.');

      final repeat = await reply(service, '4 people.');
      expect(service.sessionContext.guestCount, 4);
      expect(service.sessionContext.dateExpression, 'tomorrow');
      expect(service.sessionContext.timeExpression, isNotNull);
      expect(repeat.text.toLowerCase(), isNot(contains('how many')));
      expect(
        repeat.text.toLowerCase(),
        anyOf(contains('yes'), contains('already'), contains('anything else')),
      );
    });
  });

  group('3. Repeating the same date and time', () {
    test('acknowledges without repeating full confirmation disclaimer', () async {
      final service = RestaurantMockConversationAiService(latency: Duration.zero);
      await reply(service, 'I want to book a table.');
      await reply(service, '4 people.');
      final first = await reply(service, 'Tomorrow at 8 PM.');
      expect(first.text.toLowerCase(), contains('practice'));

      final second = await reply(service, 'Tomorrow at 8 PM.');
      expect(service.sessionContext.guestCount, 4);
      expect(service.sessionContext.dateExpression, 'tomorrow');
      expect(second.text.toLowerCase(), contains('yes'));
      expect(second.text.toLowerCase(), isNot(contains('practice only')));
      expect(second.text.toLowerCase(), isNot(contains('got it!')));
      expect(looksLikeFakeBooking(second.text), isFalse);
    });
  });

  group('4. Changing the reservation time', () {
    test('updates only time and keeps guests + date', () async {
      final service = RestaurantMockConversationAiService(latency: Duration.zero);
      await reply(service, 'I want to book a table.');
      await reply(service, '4 people.');
      await reply(service, 'Tomorrow at 8 PM.');

      final corrected = await reply(service, 'Actually, make it 9 PM.');
      expect(service.sessionContext.guestCount, 4);
      expect(service.sessionContext.dateExpression, 'tomorrow');
      expect(
        service.sessionContext.timeExpression!.toLowerCase(),
        contains('9'),
      );
      expect(
        corrected.text.toLowerCase(),
        anyOf(contains('updated'), contains('changed')),
      );
      expect(corrected.text.toLowerCase(), contains('9'));
      expect(corrected.text.toLowerCase(), isNot(contains('how many')));
      expect(looksLikeFakeBooking(corrected.text), isFalse);
    });
  });

  group('5. Changing the number of guests', () {
    test('updates guest count and preserves date/time', () async {
      final service = RestaurantMockConversationAiService(latency: Duration.zero);
      await reply(service, 'I want to book a table.');
      await reply(service, '4 people.');
      await reply(service, 'Tomorrow at 8 PM.');

      final corrected = await reply(service, 'Actually, make it 6 people.');
      expect(service.sessionContext.guestCount, 6);
      expect(service.sessionContext.dateExpression, 'tomorrow');
      expect(service.sessionContext.timeExpression, isNotNull);
      expect(corrected.text.toLowerCase(), contains('6'));
      expect(corrected.text.toLowerCase(), isNot(contains('what day and time')));
      expect(looksLikeFakeBooking(corrected.text), isFalse);
    });
  });

  group('6. Changing the conversation topic', () {
    test('switches to drinks without losing reservation draft', () async {
      final service = RestaurantMockConversationAiService(latency: Duration.zero);
      await reply(service, 'I want to book a table.');
      await reply(service, '4 people.');
      await reply(service, 'Tomorrow at 8 PM.');

      final drinks = await reply(service, 'What drinks do you have?');
      expect(service.sessionContext.topic, RestaurantTopic.drinks);
      expect(drinks.text.toLowerCase(), anyOf(contains('water'), contains('drink')));
      expect(service.sessionContext.guestCount, 4);
      expect(service.sessionContext.dateExpression, 'tomorrow');
      expect(service.sessionContext.timeExpression, isNotNull);
    });
  });

  group('7. Menu items and ingredients', () {
    test('handles menu and ingredient questions at B1', () async {
      final service = RestaurantMockConversationAiService(latency: Duration.zero);

      final menu = await reply(service, 'Could I see the menu?');
      expect(menu.text.toLowerCase(), anyOf(contains('starter'), contains('menu'), contains('dish')));
      expect(menu.text.toLowerCase(), isNot(contains(r'$')));

      final food = await reply(service, 'I want pizza.');
      expect(service.sessionContext.mentionedFoods, contains('pizza'));
      expect(food.text.toLowerCase(), contains('pizza'));

      final ingredients = await reply(service, 'What ingredients are in the pasta?');
      expect(
        ingredients.text.toLowerCase(),
        anyOf(contains('dish'), contains('ingredient'), contains('recipe')),
      );
      expect(ingredients.text.toLowerCase(), isNot(contains('confirmed')));
    });
  });

  group('8. Dietary restrictions and allergies', () {
    test('notes dietary preference and allergy safely', () async {
      final service = RestaurantMockConversationAiService(latency: Duration.zero);

      final diet = await reply(service, 'I am vegetarian.');
      expect(service.sessionContext.dietaryPreferences, contains('vegetarian'));
      expect(diet.text.toLowerCase(), contains('vegetarian'));
      expect(diet.text.toLowerCase(), anyOf(contains('staff'), contains('confirm')));

      final allergy = await reply(service, 'I am allergic to nuts.');
      expect(service.sessionContext.allergies, contains('nuts'));
      expect(allergy.text.toLowerCase(), contains('nuts'));
      expect(allergy.text.toLowerCase(), anyOf(contains('staff'), contains('waiter')));
    });
  });

  group('9. Unknown and meaningless input', () {
    test('asks for clarification and does not invent reservation details', () async {
      final service = RestaurantMockConversationAiService(latency: Duration.zero);
      await reply(service, 'I want to book a table.');
      await reply(service, '4 people.');

      final unknown = await reply(service, '???');
      expect(unknown.sender, MessageSender.ai);
      expect(unknown.text.toLowerCase(), contains('sorry'));
      expect(service.sessionContext.guestCount, 4);
      expect(service.sessionContext.dateExpression, isNull);
      expect(service.sessionContext.timeExpression, isNull);

      final noise = await reply(service, 'Purple elephant dancing');
      expect(noise.text.toLowerCase(), contains('sorry'));
      expect(service.sessionContext.guestCount, 4);
    });
  });

  group('10. B1 response quality and natural progression', () {
    test('uses intermediate phrasing and progresses after complete draft', () async {
      final service = RestaurantMockConversationAiService(latency: Duration.zero);
      await reply(service, 'I want to book a table.');
      final guests = await reply(service, '4 people.');
      expect(
        guests.text.toLowerCase(),
        anyOf(contains('table for 4'), contains('4 guests'), contains('4 people')),
      );

      final complete = await reply(service, 'Tomorrow at 8 PM.');
      expect(complete.text.toLowerCase(), anyOf(contains('got it'), contains('noted')));
      expect(
        complete.text.toLowerCase(),
        anyOf(contains('anything else'), contains('request')),
      );

      final followUp = await reply(service, 'Tomorrow at 8 PM.');
      expect(followUp.text.toLowerCase(), contains('yes'));
      expect(
        followUp.text.toLowerCase(),
        anyOf(contains('anything else'), contains('request')),
      );
      expect(followUp.text.toLowerCase(), isNot(contains('practice only')));
    });

    test('adapts greeting phrasing for Beginner, A2, B1, and B2+', () async {
      Future<String> greet(String level) async {
        final service = RestaurantMockConversationAiService(latency: Duration.zero);
        final msg = await service.generateReply(
          scenario: restaurant,
          profile: profile,
          history: const [],
          userMessage: 'Hello!',
          levelLabel: level,
        );
        return msg.text;
      }

      final beginner = await greet('Beginner');
      final a2 = await greet('A2 Beginner');
      final b1Text = await greet('B1 Intermediate');
      final b2 = await greet('B2 Upper Intermediate');

      expect(beginner.toLowerCase(), contains('hello'));
      expect(a2.toLowerCase(), contains('hello'));
      expect(b1Text.toLowerCase(), contains('hi'));
      expect(b2.toLowerCase(), contains('welcome'));
      expect(beginner, isNot(equals(b1Text)));
      expect(b1Text, isNot(equals(b2)));
    });
  });

  group('12b. Repeated identical messages', () {
    test('same user message twice does not duplicate confirmation spam', () async {
      final service = RestaurantMockConversationAiService(latency: Duration.zero);
      await reply(service, 'I want to book a table.');
      await reply(service, '4 people.');
      final first = await reply(service, 'Tomorrow at 8 PM.');
      final second = await reply(service, 'Tomorrow at 8 PM.');
      expect(first.text.toLowerCase(), contains('practice'));
      expect(second.text.toLowerCase(), contains('yes'));
      expect(second.text.toLowerCase(), isNot(contains('practice only')));
      expect(service.sessionContext.guestCount, 4);
      expect(service.sessionContext.dateExpression, 'tomorrow');
    });
  });

  group('11. Gemini quota, timeout, and network fallback', () {
    test('quota/timeout/network activate Restaurant mock and stay on fallback', () async {
      Future<void> expectFallback(String code) async {
        final primary = _FailingPrimary(code: code);
        final service = QuotaFallbackConversationAiService(
          primary: primary,
          fallback: RestaurantMockConversationAiService(latency: Duration.zero),
        );

        final first = await service.generateReply(
          scenario: restaurant,
          profile: profile,
          history: const [],
          userMessage: 'I want to book a table.',
          levelLabel: b1,
        );
        expect(service.isUsingFallback, isTrue);
        expect(first.id, startsWith('ai-fallback-'));
        expect(first.sender, MessageSender.ai);
        expect(first.text.toLowerCase(), contains('how many'));
        expect(primary.replyCalls, 1);

        final second = await service.generateReply(
          scenario: restaurant,
          profile: profile,
          history: const [],
          userMessage: '4 people.',
          levelLabel: b1,
        );
        expect(primary.replyCalls, 1);
        expect(second.id, startsWith('ai-fallback-'));
        expect(second.text.toLowerCase(), isNot(contains('how many')));
      }

      await expectFallback('quota_exceeded');
      await expectFallback('timeout');
      await expectFallback('no_internet');
    });
  });

  group('12. No duplicates / loading always stops / state consistency', () {
    test('Cubit keeps one AI reply per turn and clears typing flags', () async {
      final service = RestaurantMockConversationAiService(latency: Duration.zero);
      final cubit = ConversationCubit(
        scenario: restaurant,
        levelLabel: b1,
        aiService: service,
      );

      await cubit.stream.firstWhere(
        (s) => s.messages.isNotEmpty && !s.isAiTyping,
      );
      expect(cubit.state.isAiTyping, isFalse);
      expect(cubit.state.isSending, isFalse);
      expect(cubit.state.messages.length, 1);

      await cubit.sendMessage('I want to book a table.');
      expect(cubit.state.isAiTyping, isFalse);
      expect(cubit.state.isSending, isFalse);
      expect(cubit.state.messages.where((m) => m.isUser).length, 1);
      expect(cubit.state.messages.where((m) => m.isAi).length, 2);
      expect(cubit.state.messages.last.sender, MessageSender.ai);

      await cubit.sendMessage('4 people.');
      await cubit.sendMessage('Tomorrow at 8 PM.');
      expect(cubit.state.isAiTyping, isFalse);
      expect(cubit.state.isSending, isFalse);
      expect(service.sessionContext.hasCompleteReservationDraft, isTrue);
      expect(service.sessionContext.guestCount, 4);
      expect(looksLikeFakeBooking(cubit.state.messages.last.text), isFalse);

      final beforeRepeat = cubit.state.messages.length;
      await cubit.sendMessage('Tomorrow at 8 PM.');
      expect(cubit.state.messages.length, beforeRepeat + 2);
      expect(cubit.state.messages.last.text.toLowerCase(), contains('yes'));
      expect(cubit.state.messages.last.text.toLowerCase(), isNot(contains('practice only')));
      expect(cubit.state.isAiTyping, isFalse);

      await cubit.close();
    });

    test('fallback Cubit path also clears loading indicators', () async {
      final primary = _FailingPrimary(code: 'timeout');
      final wrapped = QuotaFallbackConversationAiService(
        primary: primary,
        fallback: RestaurantMockConversationAiService(latency: Duration.zero),
      );
      final cubit = ConversationCubit(
        scenario: restaurant,
        levelLabel: b1,
        aiService: wrapped,
      );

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

      await cubit.close();
    });
  });
}

class _FailingPrimary implements ConversationAiService {
  _FailingPrimary({required this.code});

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
      id: 'open-primary',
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
    throw ConversationAiException(
      code: code,
      userMessage: 'Simulated $code',
    );
  }
}
