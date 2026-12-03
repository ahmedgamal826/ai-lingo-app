import '../smart_mock_shared/smart_mock_dialogue.dart';
import 'travel_entities.dart';
import 'travel_intents.dart';

enum TravelTopic {
  none,
  planning,
  transport,
  accommodation,
  exploring,
  problem,
}

enum TravelAwaiting {
  none,
  destination,
  dates,
  transportChoice,
  hotelPreference,
}

class TravelSessionContext {
  TravelTopic topic = TravelTopic.none;
  TravelAwaiting awaiting = TravelAwaiting.none;
  TravelIntent? lastIntent;
  String? currentQuestionHint;

  /// Question the AI just asked that expects a short contextual answer.
  SmartMockPendingQuestion? pendingQuestion;

  /// Pending question resolved by the latest affirmation / rejection.
  SmartMockPendingQuestion? lastResolvedPending;

  SmartMockPolarity lastPolarity = SmartMockPolarity.none;

  String? destination;
  String? dates;
  String? duration;
  String? transportMode;
  bool? hotelNeed;
  final List<String> landmarks = [];
  final List<String> luggageNotes = [];
  final Set<String> askedQuestionIds = {};
  int turnCount = 0;

  void setPending(SmartMockPendingQuestion question) {
    pendingQuestion = question;
  }

  void clearPending() {
    pendingQuestion = null;
  }

  void applyTurn({
    required TravelIntent intent,
    required TravelEntities entities,
    required String rawMessage,
  }) {
    turnCount++;
    lastIntent = intent;
    if (intent == TravelIntent.unknown ||
        intent == TravelIntent.clarification ||
        intent == TravelIntent.greeting ||
        intent == TravelIntent.gratitude) {
      return;
    }

    destination = entities.destination ?? destination;
    dates = entities.dateExpression ?? dates;
    duration = entities.duration ?? duration;
    transportMode = entities.transportMode ?? transportMode;
    hotelNeed = entities.hotelNeed ?? hotelNeed;
    for (final landmark in entities.landmarks) {
      _add(landmarks, landmark);
    }
    for (final note in entities.luggageNotes) {
      _add(luggageNotes, note);
    }

    switch (intent) {
      case TravelIntent.affirmation:
      case TravelIntent.rejection:
        lastResolvedPending = pendingQuestion;
        lastPolarity = SmartMockDialogue.polarityOf(rawMessage);
        if (pendingQuestion?.id == 'hotel_need' ||
            awaiting == TravelAwaiting.hotelPreference) {
          hotelNeed = intent == TravelIntent.affirmation;
          topic = TravelTopic.accommodation;
          awaiting = hotelNeed == true
              ? (destination == null
                    ? TravelAwaiting.destination
                    : TravelAwaiting.dates)
              : _nextPlanningQuestion();
        }
        pendingQuestion = null;
      case TravelIntent.destination:
      case TravelIntent.dates:
      case TravelIntent.duration:
        topic = TravelTopic.planning;
        awaiting = _nextPlanningQuestion();
        _clearResolvedPolarity();
      case TravelIntent.flight:
      case TravelIntent.transportation:
        if (pendingQuestion?.id == 'travel_help_choice') {
          lastResolvedPending = pendingQuestion;
          pendingQuestion = null;
        }
        topic = TravelTopic.transport;
        awaiting = destination == null
            ? TravelAwaiting.destination
            : (transportMode == null
                  ? TravelAwaiting.transportChoice
                  : TravelAwaiting.dates);
        _clearResolvedPolarity();
      case TravelIntent.hotel:
        if (pendingQuestion?.id == 'hotel_need' ||
            awaiting == TravelAwaiting.hotelPreference) {
          if (hotelNeed == null &&
              SmartMockDialogue.isAffirmative(rawMessage) &&
              SmartMockDialogue.isMostlyPolar(rawMessage)) {
            hotelNeed = true;
          }
          if (pendingQuestion?.id == 'hotel_need') {
            lastResolvedPending = pendingQuestion;
            lastPolarity = SmartMockDialogue.polarityOf(rawMessage);
            pendingQuestion = null;
          }
        }
        if (pendingQuestion?.id == 'travel_help_choice') {
          lastResolvedPending = pendingQuestion;
          pendingQuestion = null;
        }
        topic = TravelTopic.accommodation;
        awaiting = destination == null
            ? TravelAwaiting.destination
            : (hotelNeed == null
                  ? TravelAwaiting.hotelPreference
                  : TravelAwaiting.dates);
        _clearResolvedPolarity();
      case TravelIntent.directions:
      case TravelIntent.sightseeing:
        if (pendingQuestion?.id == 'travel_help_choice') {
          lastResolvedPending = pendingQuestion;
          pendingQuestion = null;
        }
        topic = TravelTopic.exploring;
        awaiting = destination == null
            ? TravelAwaiting.destination
            : TravelAwaiting.none;
        _clearResolvedPolarity();
      case TravelIntent.luggage:
      case TravelIntent.travelProblem:
      case TravelIntent.askHelp:
        topic = TravelTopic.problem;
        awaiting = destination == null
            ? TravelAwaiting.destination
            : TravelAwaiting.none;
        _clearResolvedPolarity();
      case TravelIntent.greeting:
      case TravelIntent.gratitude:
      case TravelIntent.clarification:
      case TravelIntent.unknown:
        break;
    }
  }

  void _clearResolvedPolarity() {
    lastResolvedPending = null;
    lastPolarity = SmartMockPolarity.none;
  }

  TravelAwaiting _nextPlanningQuestion() {
    if (destination == null) return TravelAwaiting.destination;
    if (dates == null && duration == null) return TravelAwaiting.dates;
    if (transportMode == null) return TravelAwaiting.transportChoice;
    if (hotelNeed == null) return TravelAwaiting.hotelPreference;
    return TravelAwaiting.none;
  }

  void _add(List<String> target, String value) {
    if (value.isNotEmpty && !target.contains(value)) target.add(value);
  }
}
