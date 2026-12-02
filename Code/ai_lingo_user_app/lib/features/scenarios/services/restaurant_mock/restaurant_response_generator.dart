import '../../models/conversation_models.dart';
import 'restaurant_entities.dart';
import 'restaurant_intents.dart';
import 'restaurant_session_context.dart';
import 'restaurant_turn_delta.dart';

enum _ReplyComplexity { beginner, intermediate, advanced }

/// Builds natural Restaurant practice replies from intent + session context.
///
/// Never invents confirmed bookings, prices, or live availability.
class RestaurantResponseGenerator {
  const RestaurantResponseGenerator();

  String generate({
    required RestaurantIntent intent,
    required RestaurantEntities entities,
    required RestaurantSessionContext context,
    required ScenarioConversationProfile profile,
    required String levelLabel,
  }) {
    final complexity = _complexityFor(levelLabel);
    switch (intent) {
      case RestaurantIntent.greeting:
        return _greetingReply(context, complexity);
      case RestaurantIntent.gratitude:
        return switch (complexity) {
          _ReplyComplexity.beginner => 'You are welcome. Anything else?',
          _ReplyComplexity.intermediate =>
            'You\'re welcome. Is there anything else I can help with?',
          _ReplyComplexity.advanced =>
            'My pleasure. Anything else you\'d like to sort out?',
        };
      case RestaurantIntent.clarification:
        return _clarification(complexity);
      case RestaurantIntent.reservationRequest:
      case RestaurantIntent.reservationPartySize:
      case RestaurantIntent.reservationDate:
      case RestaurantIntent.reservationTime:
        return _reservationReply(context, complexity);
      case RestaurantIntent.menuInquiry:
        return switch (complexity) {
          _ReplyComplexity.beginner =>
            'We talk about starters, mains, and desserts. What food do you like?',
          _ReplyComplexity.intermediate =>
            'We can practice starters, mains, and desserts — I can\'t show a live menu. What kind of dish do you want?',
          _ReplyComplexity.advanced =>
            'I can help you practice menu talk (starters, mains, desserts), though I don\'t have a live menu. What are you craving?',
        };
      case RestaurantIntent.foodRecommendation:
        return _foodReply(entities, context, complexity);
      case RestaurantIntent.ingredientInquiry:
        return _ingredientReply(entities, context, complexity);
      case RestaurantIntent.dietaryRestriction:
        return _dietaryReply(entities, context, complexity);
      case RestaurantIntent.allergyInquiry:
        return _allergyReply(entities, context, complexity);
      case RestaurantIntent.drinkInquiry:
        return _drinkReply(entities, context, complexity);
      case RestaurantIntent.takeawayRequest:
        return switch (complexity) {
          _ReplyComplexity.beginner =>
            'What food would you like to take away?',
          _ReplyComplexity.intermediate =>
            'I can\'t confirm real takeaway service here — what would you like to order to go?',
          _ReplyComplexity.advanced =>
            'We can practice a takeaway order, though I can\'t confirm this restaurant\'s real service. What would you like to go?',
        };
      case RestaurantIntent.deliveryInquiry:
        return switch (complexity) {
          _ReplyComplexity.beginner =>
            'I cannot confirm delivery. Do you want takeaway instead?',
          _ReplyComplexity.intermediate =>
            'I can\'t confirm real delivery options here. Would you like to practice takeaway instead?',
          _ReplyComplexity.advanced =>
            'Delivery isn\'t something I can verify in this practice chat. Shall we switch to a takeaway order instead?',
        };
      case RestaurantIntent.paymentInquiry:
        return switch (complexity) {
          _ReplyComplexity.beginner =>
            'You can ask for the bill. Card or cash are common. Want a useful phrase?',
          _ReplyComplexity.intermediate =>
            'When you\'re ready, ask for the bill. I won\'t invent prices — want a natural phrase for the check?',
          _ReplyComplexity.advanced =>
            'You can request the bill whenever you\'re ready. I won\'t invent prices; would a polite phrase for the check help?',
        };
      case RestaurantIntent.complaint:
        return switch (complexity) {
          _ReplyComplexity.beginner =>
            'I am sorry. What happened? I can help you say it politely.',
          _ReplyComplexity.intermediate =>
            'I\'m sorry to hear that. What went wrong? I\'ll help you explain it politely.',
          _ReplyComplexity.advanced =>
            'I\'m sorry about that. Tell me what went wrong and I\'ll help you phrase a calm complaint.',
        };
      case RestaurantIntent.unknown:
        return _clarification(complexity);
    }
  }

  String _clarification(_ReplyComplexity complexity) {
    return switch (complexity) {
      _ReplyComplexity.beginner =>
        'Sorry, I did not understand. Can you say that again?',
      _ReplyComplexity.intermediate =>
        'Sorry — I didn\'t catch that. Could you say it another way?',
      _ReplyComplexity.advanced =>
        'I\'m not sure I followed. Could you rephrase that for me?',
    };
  }

  String _greetingReply(
    RestaurantSessionContext context,
    _ReplyComplexity complexity,
  ) {
    // Continue an open reservation instead of restarting the conversation.
    if (context.topic == RestaurantTopic.reservation &&
        !context.hasCompleteReservationDraft) {
      return switch (complexity) {
        _ReplyComplexity.beginner =>
          'Hi again. ${_missingPrompt(context)}',
        _ReplyComplexity.intermediate =>
          'Hi again — happy to continue the table request. ${_missingPrompt(context)}',
        _ReplyComplexity.advanced =>
          'Hello again. We can pick up the booking practice where we left off. ${_missingPrompt(context)}',
      };
    }
    if (context.hasCompleteReservationDraft) {
      return switch (complexity) {
        _ReplyComplexity.beginner =>
          'Hello again. We have ${context.reservationSummary}. Anything else?',
        _ReplyComplexity.intermediate =>
          'Hi again. I still have ${context.reservationSummary} noted. Is there anything else you\'d like to request?',
        _ReplyComplexity.advanced =>
          'Welcome back. Your practice request for ${context.reservationSummary} is still noted. What would you like next?',
      };
    }
    return switch (complexity) {
      _ReplyComplexity.beginner =>
        'Hello! Would you like a table or the menu?',
      _ReplyComplexity.intermediate =>
        'Hi there! Would you like a table, or shall we look at the menu?',
      _ReplyComplexity.advanced =>
        'Hello! Welcome in. Would you prefer a table first, or a quick look at the menu?',
    };
  }

  String _ingredientReply(
    RestaurantEntities entities,
    RestaurantSessionContext context,
    _ReplyComplexity complexity,
  ) {
    final dish = entities.foods.isNotEmpty
        ? entities.foods.first
        : (context.mentionedFoods.isNotEmpty ? context.mentionedFoods.last : null);
    if (dish != null) {
      return switch (complexity) {
        _ReplyComplexity.beginner =>
          'I do not know the exact ingredients for $dish. Please ask the staff.',
        _ReplyComplexity.intermediate =>
          'I can\'t invent the exact ingredients for $dish. Please confirm with staff — want a polite phrase to ask?',
        _ReplyComplexity.advanced =>
          'I won\'t invent a recipe for $dish. Staff should confirm ingredients; would a polite question help?',
      };
    }
    return switch (complexity) {
      _ReplyComplexity.beginner =>
        'Which dish are you asking about?',
      _ReplyComplexity.intermediate =>
        'Which dish should we ask about? I won\'t invent exact recipes.',
      _ReplyComplexity.advanced =>
        'Happy to practice ingredient questions — which dish should we focus on? I won\'t invent kitchen details.',
    };
  }

  String _reservationReply(
    RestaurantSessionContext context,
    _ReplyComplexity complexity,
  ) {
    final delta = context.lastReservationDelta;

    if (context.hasCompleteReservationDraft) {
      return _completeReservationReply(context, delta, complexity);
    }

    // Pure repeats of a known field while still collecting details.
    if (delta.isPureRepeat && delta.hasAnyMention) {
      return _acknowledgeKnownDetail(context, delta, complexity);
    }

    if (delta.hasCorrection) {
      final corrected = _correctionFocus(delta, context);
      return _vary(
        context.turnCount,
        switch (complexity) {
          _ReplyComplexity.beginner => [
            'Okay, updated to $corrected. ${_missingPrompt(context)}',
            'Sure — now $corrected. ${_missingPrompt(context)}',
          ],
          _ReplyComplexity.intermediate => [
            'Got it — I\'ve updated that to $corrected. ${_missingPrompt(context)}',
            'Thanks, changed to $corrected. ${_missingPrompt(context)}',
          ],
          _ReplyComplexity.advanced => [
            'Understood — changed to $corrected. ${_missingPrompt(context)}',
            'Noted the update to $corrected. ${_missingPrompt(context)}',
          ],
        },
      );
    }

    if (context.guestCount == null) {
      return switch (complexity) {
        _ReplyComplexity.beginner => 'Sure. How many people?',
        _ReplyComplexity.intermediate =>
          'Of course. How many people should I note for the table?',
        _ReplyComplexity.advanced =>
          'Certainly. How many guests should I put down?',
      };
    }
    if (context.dateExpression == null && context.timeExpression == null) {
      return _vary(
        context.turnCount,
        switch (complexity) {
          _ReplyComplexity.beginner => [
            'Okay, ${context.guestCount} people. What day and time?',
            'Great — ${context.guestCount} people. When would you like to come?',
          ],
          _ReplyComplexity.intermediate => [
            'Got it — a table for ${context.guestCount}. What day and time work for you?',
            'Nice, ${context.guestCount} guests. Which day and time should I note?',
          ],
          _ReplyComplexity.advanced => [
            'Perfect, ${context.guestCount} guests. Which day and time suit you?',
            'Excellent — ${context.guestCount} guests. When works best?',
          ],
        },
      );
    }
    if (context.dateExpression == null) {
      return switch (complexity) {
        _ReplyComplexity.beginner =>
          'Okay, at ${context.timeExpression}. Which day?',
        _ReplyComplexity.intermediate =>
          'Thanks, ${context.timeExpression}. Which day should I note?',
        _ReplyComplexity.advanced =>
          'Noted for ${context.timeExpression}. Which day works best?',
      };
    }
    return switch (complexity) {
      _ReplyComplexity.beginner =>
        'Okay, ${context.dateExpression}. What time?',
      _ReplyComplexity.intermediate =>
        'Noted for ${context.dateExpression}. What time would you prefer?',
      _ReplyComplexity.advanced =>
        'I have ${context.dateExpression}. What time should I add?',
    };
  }

  String _vary(int seed, List<String> options) {
    if (options.isEmpty) return '';
    return options[seed.abs() % options.length];
  }

  String _completeReservationReply(
    RestaurantSessionContext context,
    ReservationTurnDelta delta,
    _ReplyComplexity complexity,
  ) {
    final summary =
        '${context.guestCount} people, ${context.dateExpression}, at ${context.timeExpression}';
    final softSummary =
        'a table for ${context.guestCount} ${context.dateExpression} at ${context.timeExpression}';

    if (delta.hasCorrection) {
      context.completeReservationAcknowledged = true;
      final corrected = _correctionFocus(delta, context);
      return switch (complexity) {
        _ReplyComplexity.beginner =>
          'Okay, updated to $corrected. Still $summary. Anything else?',
        _ReplyComplexity.intermediate =>
          'Got it — I\'ve updated that to $corrected. Still $softSummary. Is there anything else you\'d like to request?',
        _ReplyComplexity.advanced =>
          'Understood — I\'ve changed that to $corrected. We still have $softSummary noted. Anything else you\'d like to add?',
      };
    }

    if (delta.isPureRepeat || context.completeReservationAcknowledged) {
      context.completeReservationAcknowledged = true;
      return switch (complexity) {
        _ReplyComplexity.beginner =>
          'Yes, ${context.dateExpression} at ${context.timeExpression}. Anything else?',
        _ReplyComplexity.intermediate =>
          'Yes, ${context.dateExpression} at ${context.timeExpression}. Is there anything else you\'d like to request?',
        _ReplyComplexity.advanced =>
          'Yes — ${context.dateExpression} at ${context.timeExpression} is already noted. Shall we talk about seating, the menu, or something else?',
      };
    }

    // First time all details are present.
    context.completeReservationAcknowledged = true;
    final disclaimer = _practiceDisclaimerOnce(context, complexity);
    return switch (complexity) {
      _ReplyComplexity.beginner =>
        'Thanks. $summary.$disclaimer Anything else?',
      _ReplyComplexity.intermediate =>
        'Got it! $softSummary.$disclaimer Is there anything else you\'d like to request?',
      _ReplyComplexity.advanced =>
        'I\'ve noted $softSummary.$disclaimer Would you like to add a preference or move on to something else?',
    };
  }

  String _acknowledgeKnownDetail(
    RestaurantSessionContext context,
    ReservationTurnDelta delta,
    _ReplyComplexity complexity,
  ) {
    if (delta.time == EntityChangeKind.repeated &&
        context.timeExpression != null) {
      return switch (complexity) {
        _ReplyComplexity.beginner =>
          'Yes, at ${context.timeExpression}. What else do we need?',
        _ReplyComplexity.intermediate =>
          'Yes, ${context.timeExpression} is already noted. ${_missingPrompt(context)}',
        _ReplyComplexity.advanced =>
          'Yes — ${context.timeExpression} is already on the request. ${_missingPrompt(context)}',
      };
    }
    if (delta.date == EntityChangeKind.repeated &&
        context.dateExpression != null) {
      return switch (complexity) {
        _ReplyComplexity.beginner =>
          'Yes, ${context.dateExpression}. What else do we need?',
        _ReplyComplexity.intermediate =>
          'Yes, ${context.dateExpression} is already noted. ${_missingPrompt(context)}',
        _ReplyComplexity.advanced =>
          'Yes — ${context.dateExpression} is already on the request. ${_missingPrompt(context)}',
      };
    }
    if (delta.guestCount == EntityChangeKind.repeated &&
        context.guestCount != null) {
      return switch (complexity) {
        _ReplyComplexity.beginner =>
          'Yes, ${context.guestCount} people. What else do we need?',
        _ReplyComplexity.intermediate =>
          'Yes, a table for ${context.guestCount} is already noted. ${_missingPrompt(context)}',
        _ReplyComplexity.advanced =>
          'Yes — ${context.guestCount} guests are already noted. ${_missingPrompt(context)}',
      };
    }
    return _missingPrompt(context);
  }

  String _missingPrompt(RestaurantSessionContext context) {
    if (context.guestCount == null) return 'How many people?';
    if (context.dateExpression == null && context.timeExpression == null) {
      return 'What day and time work for you?';
    }
    if (context.dateExpression == null) return 'Which day should I note?';
    if (context.timeExpression == null) return 'What time works?';
    return 'Is there anything else you\'d like to request?';
  }

  String _correctionFocus(
    ReservationTurnDelta delta,
    RestaurantSessionContext context,
  ) {
    if (delta.time == EntityChangeKind.corrected ||
        (delta.isCorrectionPhrase &&
            delta.time != EntityChangeKind.none &&
            context.timeExpression != null)) {
      return context.timeExpression!;
    }
    if (delta.date == EntityChangeKind.corrected) {
      return context.dateExpression ?? 'the new day';
    }
    if (delta.guestCount == EntityChangeKind.corrected) {
      return '${context.guestCount} people';
    }
    if (context.timeExpression != null &&
        delta.time != EntityChangeKind.none) {
      return context.timeExpression!;
    }
    return context.reservationSummary;
  }

  String _practiceDisclaimerOnce(
    RestaurantSessionContext context,
    _ReplyComplexity complexity,
  ) {
    if (context.practiceDisclaimerShown) return '';
    context.practiceDisclaimerShown = true;
    return switch (complexity) {
      _ReplyComplexity.beginner =>
        ' This is practice only — confirm with the restaurant.',
      _ReplyComplexity.intermediate =>
        ' This is practice only — please confirm a real booking with the restaurant.',
      _ReplyComplexity.advanced =>
        ' I can\'t finalize a real reservation here — please confirm with the restaurant.',
    };
  }

  String _foodReply(
    RestaurantEntities entities,
    RestaurantSessionContext context,
    _ReplyComplexity complexity,
  ) {
    final food = entities.foods.isNotEmpty
        ? entities.foods.first
        : (context.mentionedFoods.isNotEmpty ? context.mentionedFoods.last : null);
    final reservationTail = _reservationContinuationTail(context, complexity);

    if (food == 'meat') {
      final base = switch (complexity) {
        _ReplyComplexity.beginner =>
          'Of course! Do you prefer beef, chicken, or lamb?',
        _ReplyComplexity.intermediate =>
          'Of course! Do you prefer beef, chicken, or lamb?',
        _ReplyComplexity.advanced =>
          'Happy to note a meat preference — do you lean toward beef, chicken, or lamb?',
      };
      return reservationTail == null ? base : '$base $reservationTail';
    }

    if (food != null) {
      final base = switch (complexity) {
        _ReplyComplexity.beginner =>
          'Got it. Would you like me to suggest a dish with $food?',
        _ReplyComplexity.intermediate =>
          'Got it. Would you like me to suggest a dish with $food?',
        _ReplyComplexity.advanced =>
          'Noted — $food. Shall I suggest a practice dish with that?',
      };
      return reservationTail == null ? base : '$base $reservationTail';
    }

    final base = switch (complexity) {
      _ReplyComplexity.beginner =>
        'You can choose pizza, pasta, salad, or fish. What do you want?',
      _ReplyComplexity.intermediate =>
        'For practice, pizza, pasta, salad, or fish are common. What sounds good?',
      _ReplyComplexity.advanced =>
        'Common practice picks are pizza, pasta, salad, or fish. What appeals to you?',
    };
    return reservationTail == null ? base : '$base $reservationTail';
  }

  /// Continues an open reservation after a food-preference aside.
  String? _reservationContinuationTail(
    RestaurantSessionContext context,
    _ReplyComplexity complexity,
  ) {
    if (context.topic != RestaurantTopic.reservation) return null;
    if (context.hasCompleteReservationDraft) return null;

    if (context.guestCount == null) {
      return switch (complexity) {
        _ReplyComplexity.beginner => 'How many people for the table?',
        _ReplyComplexity.intermediate =>
          'How many people should I note for the table?',
        _ReplyComplexity.advanced =>
          'How many guests should I note for the table?',
      };
    }
    if (context.dateExpression == null && context.timeExpression == null) {
      return switch (complexity) {
        _ReplyComplexity.beginner => 'What day and time work for you?',
        _ReplyComplexity.intermediate => 'What day and time work for you?',
        _ReplyComplexity.advanced =>
          'Which day and time should we put on the practice booking?',
      };
    }
    if (context.dateExpression == null) {
      return switch (complexity) {
        _ReplyComplexity.beginner => 'Which day?',
        _ReplyComplexity.intermediate => 'Which day works best?',
        _ReplyComplexity.advanced => 'Which day should we note?',
      };
    }
    if (context.timeExpression == null) {
      return switch (complexity) {
        _ReplyComplexity.beginner => 'What time?',
        _ReplyComplexity.intermediate => 'What time works for you?',
        _ReplyComplexity.advanced => 'What time should we note?',
      };
    }
    return null;
  }

  String _dietaryReply(
    RestaurantEntities entities,
    RestaurantSessionContext context,
    _ReplyComplexity complexity,
  ) {
    final diet = entities.dietaryPreferences.isNotEmpty
        ? entities.dietaryPreferences.first
        : (context.dietaryPreferences.isNotEmpty
            ? context.dietaryPreferences.last
            : 'dietary needs');
    final reservationTail = _reservationContinuationTail(context, complexity);
    final base = switch (complexity) {
      _ReplyComplexity.beginner =>
        'Okay, I noted $diet. Please ask the staff to confirm.',
      _ReplyComplexity.intermediate =>
        'Thanks — I noted $diet for this practice chat. Please confirm real options with staff.',
      _ReplyComplexity.advanced =>
        'I\'ll keep $diet in mind here. Please double-check with staff, since I can\'t verify the kitchen.',
    };
    return reservationTail == null ? base : '$base $reservationTail';
  }

  String _allergyReply(
    RestaurantEntities entities,
    RestaurantSessionContext context,
    _ReplyComplexity complexity,
  ) {
    if (context.awaiting == RestaurantAwaiting.allergyDetails &&
        entities.allergies.isEmpty &&
        context.allergies.isEmpty) {
      return switch (complexity) {
        _ReplyComplexity.beginner =>
          'What allergy do you have? For example nuts or dairy.',
        _ReplyComplexity.intermediate =>
          'Which allergy should I note — for example nuts, dairy, or shellfish?',
        _ReplyComplexity.advanced =>
          'Which allergy should I record so we can practice asking staff safely?',
      };
    }
    final allergy = entities.allergies.isNotEmpty
        ? entities.allergies.join(', ')
        : context.allergies.join(', ');
    return switch (complexity) {
      _ReplyComplexity.beginner =>
        'Thank you. I noted: $allergy. Please tell the waiter too.',
      _ReplyComplexity.intermediate =>
        'Thanks — I\'ve noted $allergy for practice. Please also tell real staff.',
      _ReplyComplexity.advanced =>
        'Noted: $allergy. Please inform staff as well; I can\'t verify ingredients here.',
    };
  }

  String _drinkReply(
    RestaurantEntities entities,
    RestaurantSessionContext context,
    _ReplyComplexity complexity,
  ) {
    final drink = entities.drinks.isNotEmpty
        ? entities.drinks.first
        : (context.mentionedDrinks.isNotEmpty
            ? context.mentionedDrinks.last
            : null);
    if (drink != null) {
      return switch (complexity) {
        _ReplyComplexity.beginner =>
          'Okay, $drink. Anything else?',
        _ReplyComplexity.intermediate =>
          'Sure — $drink. Would you like anything else to drink or eat?',
        _ReplyComplexity.advanced =>
          '$drink it is. Anything else to drink or eat?',
      };
    }
    return switch (complexity) {
      _ReplyComplexity.beginner =>
        'Water, juice, tea, or coffee are common. What do you want?',
      _ReplyComplexity.intermediate =>
        'Common practice options are water, juice, tea, or coffee. What would you like?',
      _ReplyComplexity.advanced =>
        'We can practice with water, juice, tea, or coffee — I can\'t confirm a live list. What would you like?',
    };
  }

  _ReplyComplexity _complexityFor(String levelLabel) {
    final lower = levelLabel.toLowerCase();
    if (lower.contains('a1') ||
        lower.contains('a2') ||
        lower.contains('beginner') ||
        lower.contains('elementary')) {
      return _ReplyComplexity.beginner;
    }
    if (lower.contains('b2') ||
        lower.contains('c1') ||
        lower.contains('c2') ||
        lower.contains('advanced') ||
        lower.contains('upper')) {
      return _ReplyComplexity.advanced;
    }
    // Default B1 / intermediate — not hardcoded as beginner phrasing.
    return _ReplyComplexity.intermediate;
  }
}
