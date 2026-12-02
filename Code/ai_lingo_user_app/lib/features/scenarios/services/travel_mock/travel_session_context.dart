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

  String? destination;
  String? dates;
  String? duration;
  String? transportMode;
  bool? hotelNeed;
  final List<String> landmarks = [];
  final List<String> luggageNotes = [];
  final Set<String> askedQuestionIds = {};
  int turnCount = 0;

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
      case TravelIntent.destination:
      case TravelIntent.dates:
      case TravelIntent.duration:
        topic = TravelTopic.planning;
        awaiting = _nextPlanningQuestion();
      case TravelIntent.flight:
      case TravelIntent.transportation:
        topic = TravelTopic.transport;
        awaiting = destination == null
            ? TravelAwaiting.destination
            : (transportMode == null
                  ? TravelAwaiting.transportChoice
                  : TravelAwaiting.dates);
      case TravelIntent.hotel:
        topic = TravelTopic.accommodation;
        awaiting = destination == null
            ? TravelAwaiting.destination
            : (hotelNeed == null
                  ? TravelAwaiting.hotelPreference
                  : TravelAwaiting.dates);
      case TravelIntent.directions:
      case TravelIntent.sightseeing:
        topic = TravelTopic.exploring;
        awaiting = destination == null
            ? TravelAwaiting.destination
            : TravelAwaiting.none;
      case TravelIntent.luggage:
      case TravelIntent.travelProblem:
      case TravelIntent.askHelp:
        topic = TravelTopic.problem;
        awaiting = destination == null
            ? TravelAwaiting.destination
            : TravelAwaiting.none;
      case TravelIntent.greeting:
      case TravelIntent.gratitude:
      case TravelIntent.clarification:
      case TravelIntent.unknown:
        break;
    }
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
