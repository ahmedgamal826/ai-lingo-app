import '../../models/conversation_models.dart';
import '../smart_mock_shared/smart_mock_level.dart';
import 'travel_entities.dart';
import 'travel_intents.dart';
import 'travel_session_context.dart';

class TravelResponseGenerator {
  const TravelResponseGenerator();

  String generate({
    required TravelIntent intent,
    required TravelEntities entities,
    required TravelSessionContext context,
    required ScenarioConversationProfile profile,
    required String levelLabel,
  }) {
    final level = SmartMockLevel.fromLabel(levelLabel);
    final simple =
        level == SmartMockComplexity.a1 || level == SmartMockComplexity.a2;

    switch (intent) {
      case TravelIntent.greeting:
        return _question(
          context,
          'destination',
          simple
              ? 'Hello! Where do you want to go?'
              : 'Hello! Where would you like to travel, and how can I help you plan?',
        );
      case TravelIntent.destination:
        final destination =
            entities.destination ?? context.destination ?? 'there';
        if (context.dates == null && context.duration == null) {
          return _question(
            context,
            'dates-$destination',
            simple
                ? 'Great. When will you go to $destination?'
                : 'Great choice. When are you planning to travel to $destination?',
          );
        }
        return _transportQuestion(context, destination, simple);
      case TravelIntent.dates:
      case TravelIntent.duration:
        if (context.destination == null) {
          return _question(
            context,
            'destination',
            simple
                ? 'Where do you want to go?'
                : 'Thanks. Which destination are you considering?',
          );
        }
        return _transportQuestion(context, context.destination!, simple);
      case TravelIntent.flight:
        final destination = context.destination;
        if (destination == null) {
          return _question(
            context,
            'flight-destination',
            simple
                ? 'Where do you want to fly?'
                : 'Which destination would you like to fly to?',
          );
        }
        return simple
            ? 'We can practice asking about a flight to $destination. I cannot check or book a real flight. What date will you travel?'
            : 'I can help you practice discussing a flight to $destination, but I cannot verify live schedules, prices, availability, or make a booking. What dates are you considering?';
      case TravelIntent.hotel:
        final destination = context.destination;
        if (destination == null) {
          return _question(
            context,
            'hotel-destination',
            simple
                ? 'Which city do you need a hotel in?'
                : 'Which destination should we use for the hotel practice?',
          );
        }
        return simple
            ? 'We can practice asking for a hotel in $destination. I cannot confirm a real room or price. What dates do you need?'
            : 'I can help you practice a hotel request in $destination, but I cannot confirm real availability, prices, or a booking. What dates and preferences do you have?';
      case TravelIntent.transportation:
        return simple
            ? 'Bus, train, metro, and taxi are common choices. Check the real route before you travel. Which do you prefer?'
            : 'We can compare language for buses, trains, the metro, or taxis. Please check a current local source for actual routes and schedules. Which option would you prefer?';
      case TravelIntent.directions:
        return simple
            ? 'What place do you want to find? I cannot check your live location.'
            : 'Which place are you trying to reach? I can help with useful direction phrases, but I cannot see your live location or verify a current route.';
      case TravelIntent.sightseeing:
        final place = context.destination;
        if (place == null) {
          return _question(
            context,
            'sightseeing-destination',
            simple
                ? 'Which city do you want to visit?'
                : 'Which destination would you like sightseeing ideas for?',
          );
        }
        return simple
            ? 'What do you like in $place: museums, landmarks, or parks? Check opening times before you go.'
            : 'What interests you most in $place—museums, landmarks, local areas, or parks? Please verify current opening times and access details.';
      case TravelIntent.luggage:
        return simple
            ? 'What is the luggage problem? Check your airline rules for real limits.'
            : 'Tell me what you need to ask about your luggage. Airline limits vary, so please verify the current rules with your carrier.';
      case TravelIntent.travelProblem:
        return simple
            ? 'I am sorry. What happened? For an emergency, contact local staff or emergency services.'
            : 'I’m sorry you’re dealing with that. What happened? If this is urgent or unsafe, contact local staff, your provider, or local emergency services.';
      case TravelIntent.askHelp:
        return context.destination == null
            ? _question(
                context,
                'destination',
                simple
                    ? 'Yes. Where do you want to go?'
                    : 'Of course. Where would you like to go, and what do you need help with?',
              )
            : (simple
                  ? 'Yes. Do you need help with flights, hotels, or directions?'
                  : 'Of course. Would you like help practicing flights, accommodation, local transport, directions, or sightseeing?');
      case TravelIntent.gratitude:
        return simple
            ? 'You are welcome. Have a good trip!'
            : 'You’re welcome. I hope your travel planning goes smoothly.';
      case TravelIntent.clarification:
      case TravelIntent.unknown:
        return simple
            ? 'Could you clarify where you would like to go?'
            : 'I didn’t quite understand. Could you clarify where you would like to go and what travel help you need?';
    }
  }

  String _transportQuestion(
    TravelSessionContext context,
    String destination,
    bool simple,
  ) {
    return _question(
      context,
      'transport-$destination',
      simple
          ? 'How will you travel to $destination: plane, train, or bus?'
          : 'How would you prefer to travel to $destination—for example, by plane, train, or bus?',
    );
  }

  String _question(TravelSessionContext context, String id, String text) {
    if (id.contains('destination')) {
      context.awaiting = TravelAwaiting.destination;
    } else if (id.startsWith('dates-')) {
      context.awaiting = TravelAwaiting.dates;
    } else if (id.startsWith('transport-')) {
      context.awaiting = TravelAwaiting.transportChoice;
    }
    if (!context.askedQuestionIds.add(id)) {
      context.currentQuestionHint = null;
      return 'Thank you. I have noted that for this practice trip.';
    }
    context.currentQuestionHint = id;
    return text;
  }
}
