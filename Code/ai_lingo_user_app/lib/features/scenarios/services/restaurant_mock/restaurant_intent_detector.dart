import '../smart_mock_shared/smart_mock_dialogue.dart';
import 'restaurant_entities.dart';
import 'restaurant_intents.dart';
import 'restaurant_knowledge.dart';
import 'restaurant_session_context.dart';
import 'restaurant_text_normalizer.dart';

/// Detects Restaurant intents from normalized text + session context.
class RestaurantIntentDetector {
  const RestaurantIntentDetector();

  RestaurantIntent detect({
    required String rawMessage,
    required RestaurantEntities entities,
    required RestaurantSessionContext context,
  }) {
    final text = RestaurantTextNormalizer.normalize(rawMessage);
    if (text.isEmpty || RestaurantTextNormalizer.isLowSignal(rawMessage)) {
      return RestaurantIntent.unknown;
    }

    // Resolve pending AI questions before isolated keyword matching.
    final pending = context.pendingQuestion;
    if (pending != null) {
      if (pending.expected == SmartMockExpectedAnswer.choice) {
        final choice = SmartMockDialogue.matchChoice(
          rawMessage,
          pending.choices.isNotEmpty
              ? pending.choices
              : RestaurantKnowledge.cookingStyles,
        );
        if (choice != null) {
          return RestaurantIntent.choiceAnswer;
        }
      }
      if (pending.expected == SmartMockExpectedAnswer.yesNo ||
          pending.expected == SmartMockExpectedAnswer.choice) {
        final polarity = SmartMockDialogue.polarityOf(rawMessage);
        if (polarity == SmartMockPolarity.affirmative &&
            SmartMockDialogue.isMostlyPolar(rawMessage)) {
          return RestaurantIntent.affirmation;
        }
        if (polarity == SmartMockPolarity.negative &&
            SmartMockDialogue.isMostlyPolar(rawMessage)) {
          return RestaurantIntent.rejection;
        }
        if (polarity == SmartMockPolarity.maybe &&
            SmartMockDialogue.isMostlyPolar(rawMessage)) {
          return RestaurantIntent.affirmation;
        }
      }
      // Short entity answers while awaiting a food / order choice.
      if (pending.expected == SmartMockExpectedAnswer.entity &&
          entities.foods.isNotEmpty) {
        return RestaurantIntent.foodRecommendation;
      }
    }

    if (RestaurantTextNormalizer.containsAny(text, RestaurantKnowledge.gratitude)) {
      return RestaurantIntent.gratitude;
    }
    if (RestaurantTextNormalizer.containsAny(
      text,
      RestaurantKnowledge.clarificationCues,
    )) {
      return RestaurantIntent.clarification;
    }
    if (RestaurantTextNormalizer.containsAny(
          text,
          RestaurantKnowledge.greetings,
        ) &&
        text.split(' ').length <= 4) {
      return RestaurantIntent.greeting;
    }

    if (RestaurantTextNormalizer.containsAny(
      text,
      RestaurantKnowledge.complaintCues,
    )) {
      return RestaurantIntent.complaint;
    }
    if (RestaurantTextNormalizer.containsAny(
      text,
      RestaurantKnowledge.paymentCues,
    )) {
      return RestaurantIntent.paymentInquiry;
    }
    if (RestaurantTextNormalizer.containsAny(
      text,
      RestaurantKnowledge.deliveryCues,
    )) {
      return RestaurantIntent.deliveryInquiry;
    }
    if (RestaurantTextNormalizer.containsAny(
      text,
      RestaurantKnowledge.takeawayCues,
    )) {
      return RestaurantIntent.takeawayRequest;
    }
    if (RestaurantTextNormalizer.containsAny(
          text,
          RestaurantKnowledge.allergyCues,
        ) ||
        entities.allergies.isNotEmpty) {
      return RestaurantIntent.allergyInquiry;
    }
    if (RestaurantTextNormalizer.containsAny(
          text,
          RestaurantKnowledge.dietaryCues,
        ) ||
        RestaurantTextNormalizer.containsAny(
          text,
          RestaurantKnowledge.meatAvoidanceCues,
        ) ||
        entities.dietaryPreferences.isNotEmpty) {
      return RestaurantIntent.dietaryRestriction;
    }
    if (RestaurantTextNormalizer.containsAny(
      text,
      RestaurantKnowledge.ingredientCues,
    )) {
      return RestaurantIntent.ingredientInquiry;
    }
    if (RestaurantTextNormalizer.containsAny(
          text,
          RestaurantKnowledge.drinkCues,
        ) ||
        entities.drinks.isNotEmpty) {
      return RestaurantIntent.drinkInquiry;
    }
    if (RestaurantTextNormalizer.containsAny(
          text,
          RestaurantKnowledge.recommendationCues,
        ) ||
        RestaurantTextNormalizer.containsAny(
          text,
          RestaurantKnowledge.foodPreferenceCues,
        )) {
      return RestaurantIntent.foodRecommendation;
    }
    final hasMenuCue = RestaurantTextNormalizer.containsAny(
      text,
      RestaurantKnowledge.menuCues,
    );
    if (hasMenuCue || entities.foods.isNotEmpty) {
      // Prefer food answers mid-flow; menu questions stay menuInquiry.
      // Use word boundaries so "meat" does not count as "eat".
      final prefersFood = entities.foods.isNotEmpty &&
          RegExp(r'\b(order|want|like|prefer|eat)\b').hasMatch(text);
      final contextualFoodAnswer = entities.foods.isNotEmpty &&
          (context.topic == RestaurantTopic.reservation ||
              context.topic == RestaurantTopic.ordering ||
              context.awaiting == RestaurantAwaiting.orderChoice ||
              context.mentionedFoods.isNotEmpty);
      if (prefersFood || contextualFoodAnswer) {
        return RestaurantIntent.foodRecommendation;
      }
      if (hasMenuCue) {
        return RestaurantIntent.menuInquiry;
      }
      return RestaurantIntent.foodRecommendation;
    }
    if (RestaurantTextNormalizer.containsAny(
      text,
      RestaurantKnowledge.reservationCues,
    )) {
      return RestaurantIntent.reservationRequest;
    }

    // Natural guest-count phrasing even without an explicit "book/reserve" cue.
    if (entities.guestCount != null &&
        RegExp(
          r'\b(of us|we are|we re|people|persons|guests|diners|party of|table for)\b',
        ).hasMatch(text)) {
      return RestaurantIntent.reservationPartySize;
    }

    // Context-aware short answers for an open (or already drafted) reservation.
    if (context.awaiting == RestaurantAwaiting.partySize &&
        entities.guestCount != null) {
      return RestaurantIntent.reservationPartySize;
    }
    if (context.awaiting == RestaurantAwaiting.date &&
        entities.dateExpression != null) {
      return RestaurantIntent.reservationDate;
    }
    if (context.awaiting == RestaurantAwaiting.time &&
        entities.timeExpression != null) {
      return RestaurantIntent.reservationTime;
    }
    if (context.awaiting == RestaurantAwaiting.dateOrTime) {
      if (entities.dateExpression != null && entities.timeExpression != null) {
        return RestaurantIntent.reservationTime;
      }
      if (entities.dateExpression != null) {
        return RestaurantIntent.reservationDate;
      }
      if (entities.timeExpression != null) {
        return RestaurantIntent.reservationTime;
      }
    }

    final inReservation =
        context.topic == RestaurantTopic.reservation ||
        context.hasCompleteReservationDraft;

    if (entities.guestCount != null &&
        (inReservation || context.awaiting == RestaurantAwaiting.partySize)) {
      return RestaurantIntent.reservationPartySize;
    }
    // Prefer time when both date and time appear (common repeat/correction).
    if (entities.timeExpression != null && inReservation) {
      return RestaurantIntent.reservationTime;
    }
    if (entities.dateExpression != null && inReservation) {
      return RestaurantIntent.reservationDate;
    }
    // Short date/time answers while a reservation draft is open.
    if (context.topic == RestaurantTopic.reservation) {
      if (entities.timeExpression != null) {
        return RestaurantIntent.reservationTime;
      }
      if (entities.dateExpression != null) {
        return RestaurantIntent.reservationDate;
      }
    }

    if (RestaurantTextNormalizer.containsAny(
      text,
      RestaurantKnowledge.greetings,
    )) {
      return RestaurantIntent.greeting;
    }

    return RestaurantIntent.unknown;
  }
}
