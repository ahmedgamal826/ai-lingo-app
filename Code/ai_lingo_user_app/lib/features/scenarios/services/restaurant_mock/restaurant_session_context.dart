import '../smart_mock_shared/smart_mock_dialogue.dart';
import 'restaurant_entities.dart';
import 'restaurant_intents.dart';
import 'restaurant_knowledge.dart';
import 'restaurant_text_normalizer.dart';
import 'restaurant_turn_delta.dart';

enum RestaurantTopic { none, reservation, ordering, drinks, payment, complaint }

enum RestaurantAwaiting {
  none,
  partySize,
  date,
  time,
  dateOrTime,
  allergyDetails,
  orderChoice,
}

/// Mutable in-session Restaurant context (not persisted).
class RestaurantSessionContext {
  RestaurantTopic topic = RestaurantTopic.none;
  RestaurantAwaiting awaiting = RestaurantAwaiting.none;
  RestaurantIntent? lastIntent;

  /// Question the AI just asked that expects a short contextual answer.
  SmartMockPendingQuestion? pendingQuestion;

  /// Pending question resolved by the latest affirmation / rejection / choice.
  SmartMockPendingQuestion? lastResolvedPending;

  SmartMockPolarity lastPolarity = SmartMockPolarity.none;

  /// Matched choice token for [RestaurantIntent.choiceAnswer].
  String? lastChoice;

  /// Cooking style confirmed for a suggested dish (grilled / fried…).
  String? preferredCookingStyle;

  /// Last dish suggestion offered in practice (not a real menu item claim).
  String? lastSuggestedDish;

  final List<String> rejectedSuggestions = [];

  int? guestCount;
  String? dateExpression;
  String? timeExpression;
  final List<String> mentionedFoods = [];
  final List<String> mentionedDrinks = [];
  final List<String> dietaryPreferences = [];
  final List<String> allergies = [];
  int turnCount = 0;

  /// Latest reservation field changes for response generation.
  ReservationTurnDelta lastReservationDelta = const ReservationTurnDelta();

  bool practiceDisclaimerShown = false;
  bool completeReservationAcknowledged = false;

  static String normalizeValue(String value) =>
      RestaurantTextNormalizer.normalize(value);

  void setPending(SmartMockPendingQuestion question) {
    pendingQuestion = question;
  }

  void clearPending() {
    pendingQuestion = null;
  }

  ReservationTurnDelta applyTurn({
    required RestaurantIntent intent,
    required RestaurantEntities entities,
    String rawMessage = '',
  }) {
    turnCount += 1;
    lastIntent = intent;

    final correctionPhrase = _looksLikeCorrection(rawMessage);
    final guestChange = _classifyIntChange(guestCount, entities.guestCount);
    final dateChange = _classifyStringChange(dateExpression, entities.dateExpression);
    final timeChange = _classifyStringChange(timeExpression, entities.timeExpression);

    lastReservationDelta = ReservationTurnDelta(
      guestCount: guestChange,
      date: dateChange,
      time: timeChange,
      isCorrectionPhrase: correctionPhrase,
    );

    if (entities.guestCount != null) {
      guestCount = entities.guestCount;
    }
    if (entities.dateExpression != null) {
      dateExpression = entities.dateExpression;
    }
    if (entities.timeExpression != null) {
      timeExpression = entities.timeExpression;
    }
    for (final food in entities.foods) {
      if (!mentionedFoods.contains(food)) mentionedFoods.add(food);
    }
    for (final drink in entities.drinks) {
      if (!mentionedDrinks.contains(drink)) mentionedDrinks.add(drink);
    }
    for (final diet in entities.dietaryPreferences) {
      if (!dietaryPreferences.contains(diet)) dietaryPreferences.add(diet);
    }
    for (final allergy in entities.allergies) {
      if (!allergies.contains(allergy)) allergies.add(allergy);
    }

    switch (intent) {
      case RestaurantIntent.affirmation:
      case RestaurantIntent.rejection:
      case RestaurantIntent.choiceAnswer:
        lastResolvedPending = pendingQuestion;
        lastPolarity = SmartMockDialogue.polarityOf(rawMessage);
        if (intent == RestaurantIntent.choiceAnswer) {
          lastChoice = SmartMockDialogue.matchChoice(
                rawMessage,
                pendingQuestion?.choices.isNotEmpty == true
                    ? pendingQuestion!.choices
                    : RestaurantKnowledge.cookingStyles,
              );
          if (lastChoice != null &&
              (pendingQuestion?.id == 'cooking_style' ||
                  RestaurantKnowledge.cookingStyles.contains(lastChoice))) {
            preferredCookingStyle = lastChoice;
          }
        } else {
          lastChoice = null;
        }
        pendingQuestion = null;
      case RestaurantIntent.reservationRequest:
      case RestaurantIntent.reservationPartySize:
      case RestaurantIntent.reservationDate:
      case RestaurantIntent.reservationTime:
        topic = RestaurantTopic.reservation;
        awaiting = _nextReservationAwaiting();
        _clearResolvedPolarity();
      case RestaurantIntent.menuInquiry:
      case RestaurantIntent.foodRecommendation:
      case RestaurantIntent.ingredientInquiry:
      case RestaurantIntent.dietaryRestriction:
        // Keep an open reservation draft; food preference is a side note.
        final reservationOpen =
            topic == RestaurantTopic.reservation ||
            hasCompleteReservationDraft ||
            guestCount != null ||
            dateExpression != null ||
            timeExpression != null;
        if (reservationOpen && !hasCompleteReservationDraft) {
          topic = RestaurantTopic.reservation;
          awaiting = _nextReservationAwaiting();
        } else if (reservationOpen && hasCompleteReservationDraft) {
          topic = RestaurantTopic.reservation;
          awaiting = RestaurantAwaiting.none;
        } else {
          topic = RestaurantTopic.ordering;
          awaiting = mentionedFoods.isEmpty
              ? RestaurantAwaiting.orderChoice
              : RestaurantAwaiting.none;
        }
        _clearResolvedPolarity();
      case RestaurantIntent.allergyInquiry:
        topic = RestaurantTopic.ordering;
        awaiting = allergies.isEmpty
            ? RestaurantAwaiting.allergyDetails
            : RestaurantAwaiting.none;
        _clearResolvedPolarity();
      case RestaurantIntent.drinkInquiry:
        topic = RestaurantTopic.drinks;
        awaiting = RestaurantAwaiting.none;
        _clearResolvedPolarity();
      case RestaurantIntent.paymentInquiry:
        topic = RestaurantTopic.payment;
        awaiting = RestaurantAwaiting.none;
        _clearResolvedPolarity();
      case RestaurantIntent.complaint:
        topic = RestaurantTopic.complaint;
        awaiting = RestaurantAwaiting.none;
        _clearResolvedPolarity();
      case RestaurantIntent.takeawayRequest:
      case RestaurantIntent.deliveryInquiry:
        topic = RestaurantTopic.ordering;
        awaiting = RestaurantAwaiting.none;
        _clearResolvedPolarity();
      case RestaurantIntent.greeting:
      case RestaurantIntent.gratitude:
      case RestaurantIntent.clarification:
        break;
      case RestaurantIntent.unknown:
        break;
    }

    return lastReservationDelta;
  }

  void _clearResolvedPolarity() {
    lastResolvedPending = null;
    lastPolarity = SmartMockPolarity.none;
    lastChoice = null;
  }

  EntityChangeKind _classifyIntChange(int? previous, int? incoming) {
    if (incoming == null) return EntityChangeKind.none;
    if (previous == null) return EntityChangeKind.added;
    if (previous == incoming) return EntityChangeKind.repeated;
    return EntityChangeKind.corrected;
  }

  EntityChangeKind _classifyStringChange(String? previous, String? incoming) {
    if (incoming == null || incoming.trim().isEmpty) {
      return EntityChangeKind.none;
    }
    if (previous == null || previous.trim().isEmpty) {
      return EntityChangeKind.added;
    }
    if (normalizeValue(previous) == normalizeValue(incoming)) {
      return EntityChangeKind.repeated;
    }
    return EntityChangeKind.corrected;
  }

  bool _looksLikeCorrection(String rawMessage) {
    final text = RestaurantTextNormalizer.normalize(rawMessage);
    return text.contains('actually') ||
        text.contains('make it') ||
        text.contains('change') ||
        text.contains('instead') ||
        text.contains('rather') ||
        text.startsWith('no ') ||
        text.contains('not ') &&
            (text.contains('pm') ||
                text.contains('am') ||
                RegExp(r'\b\d{1,2}\b').hasMatch(text));
  }

  RestaurantAwaiting _nextReservationAwaiting() {
    if (guestCount == null) return RestaurantAwaiting.partySize;
    if (dateExpression == null && timeExpression == null) {
      return RestaurantAwaiting.dateOrTime;
    }
    if (dateExpression == null) return RestaurantAwaiting.date;
    if (timeExpression == null) return RestaurantAwaiting.time;
    return RestaurantAwaiting.none;
  }

  bool get hasCompleteReservationDraft =>
      guestCount != null &&
      dateExpression != null &&
      timeExpression != null;

  String get reservationSummary {
    final parts = <String>[];
    if (guestCount != null) parts.add('$guestCount people');
    if (dateExpression != null) parts.add(dateExpression!);
    if (timeExpression != null) parts.add(timeExpression!);
    return parts.join(', ');
  }
}
