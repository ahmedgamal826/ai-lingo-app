import '../smart_mock_shared/smart_mock_dialogue.dart';
import '../smart_mock_shared/smart_mock_text_normalizer.dart';
import 'travel_entities.dart';
import 'travel_intents.dart';
import 'travel_knowledge.dart';
import 'travel_session_context.dart';

class TravelIntentDetector {
  const TravelIntentDetector();

  TravelIntent detect({
    required String rawMessage,
    required TravelEntities entities,
    required TravelSessionContext context,
  }) {
    final text = SmartMockTextNormalizer.normalize(rawMessage);
    if (SmartMockTextNormalizer.isLowSignal(rawMessage)) {
      return TravelIntent.unknown;
    }

    // Resolve pending AI questions before isolated keyword matching.
    final pending = context.pendingQuestion;
    if (pending != null) {
      if (pending.expected == SmartMockExpectedAnswer.choice) {
        final choice = SmartMockDialogue.matchChoice(
          rawMessage,
          pending.choices.isNotEmpty
              ? pending.choices
              : const ['flights', 'hotels', 'directions', 'flight', 'hotel'],
        );
        if (choice != null) {
          if (choice.startsWith('flight')) return TravelIntent.flight;
          if (choice.startsWith('hotel')) return TravelIntent.hotel;
          if (choice == 'directions') return TravelIntent.directions;
        }
      }
      if (pending.expected == SmartMockExpectedAnswer.yesNo ||
          pending.expected == SmartMockExpectedAnswer.choice) {
        final polarity = SmartMockDialogue.polarityOf(rawMessage);
        // hotel_need yes → hotel path with hotelNeed=true in applyTurn.
        if (pending.id == 'hotel_need' &&
            polarity == SmartMockPolarity.affirmative &&
            SmartMockDialogue.isMostlyPolar(rawMessage)) {
          return TravelIntent.hotel;
        }
        if (polarity == SmartMockPolarity.affirmative &&
            SmartMockDialogue.isMostlyPolar(rawMessage)) {
          return TravelIntent.affirmation;
        }
        if (polarity == SmartMockPolarity.negative &&
            SmartMockDialogue.isMostlyPolar(rawMessage)) {
          return TravelIntent.rejection;
        }
      }
    }

    // Awaiting hotel preference + short yes → hotel.
    if (context.awaiting == TravelAwaiting.hotelPreference &&
        SmartMockDialogue.isAffirmative(rawMessage) &&
        SmartMockDialogue.isMostlyPolar(rawMessage)) {
      return TravelIntent.hotel;
    }
    if (context.awaiting == TravelAwaiting.hotelPreference &&
        SmartMockDialogue.isNegative(rawMessage) &&
        SmartMockDialogue.isMostlyPolar(rawMessage)) {
      return TravelIntent.rejection;
    }

    if (isGibberish(text, entities)) {
      return TravelIntent.unknown;
    }
    if (_has(text, TravelKnowledge.gratitude)) return TravelIntent.gratitude;
    if (_has(text, TravelKnowledge.clarificationCues)) {
      return TravelIntent.clarification;
    }
    if (text.split(' ').length <= 4 && _has(text, TravelKnowledge.greetings)) {
      return TravelIntent.greeting;
    }
    if (_has(text, TravelKnowledge.problemCues)) {
      return TravelIntent.travelProblem;
    }
    if (_has(text, TravelKnowledge.directionCues)) {
      return TravelIntent.directions;
    }
    if (_has(text, TravelKnowledge.flightCues)) return TravelIntent.flight;
    if (_has(text, TravelKnowledge.hotelCues)) return TravelIntent.hotel;
    if (_has(text, TravelKnowledge.sightseeingCues) ||
        entities.landmarks.isNotEmpty) {
      return TravelIntent.sightseeing;
    }
    if (_has(text, TravelKnowledge.luggageCues)) return TravelIntent.luggage;
    if (_has(text, TravelKnowledge.transportationCues)) {
      return TravelIntent.transportation;
    }
    if (_has(text, TravelKnowledge.bookingCues)) {
      return TravelIntent.transportation;
    }
    if (_has(text, TravelKnowledge.helpCues)) return TravelIntent.askHelp;
    if (entities.duration != null) return TravelIntent.duration;
    if (entities.dateExpression != null) return TravelIntent.dates;
    if (entities.destination != null ||
        _has(text, TravelKnowledge.destinationCues)) {
      return TravelIntent.destination;
    }

    switch (context.awaiting) {
      case TravelAwaiting.destination:
        if (entities.destination != null) return TravelIntent.destination;
      case TravelAwaiting.dates:
        if (entities.dateExpression != null) return TravelIntent.dates;
        if (entities.duration != null) return TravelIntent.duration;
      case TravelAwaiting.transportChoice:
        if (entities.transportMode != null) {
          return entities.transportMode == 'flight' ||
                  entities.transportMode == 'plane'
              ? TravelIntent.flight
              : TravelIntent.transportation;
        }
      case TravelAwaiting.hotelPreference:
        if (entities.hotelNeed != null) return TravelIntent.hotel;
      case TravelAwaiting.none:
        break;
    }
    return TravelIntent.unknown;
  }

  bool isGibberish(String text, TravelEntities entities) {
    if (text.isEmpty) return true;
    final words = text.split(' ');
    final known = <String>{
      ...TravelKnowledge.greetings,
      ...TravelKnowledge.destinations,
      ...TravelKnowledge.transportModes,
      ...TravelKnowledge.dateWords,
      ...TravelKnowledge.durationUnits,
      'i',
      'a',
      'an',
      'am',
      'is',
      'are',
      'at',
      'in',
      'on',
      'to',
      'for',
      'the',
      'my',
      'we',
      'with',
      'and',
      'or',
      'need',
      'want',
      'go',
      'going',
      'travel',
      'trip',
      'yes',
      'no',
    };
    final hasLongVowelless = words.any(
      (word) => word.length >= 4 && !RegExp(r'[aeiouy]').hasMatch(word),
    );
    if (hasLongVowelless) return true;
    if (text.length <= 4 &&
        !RegExp(r'[aeiouy]').hasMatch(text) &&
        !known.contains(text)) {
      return true;
    }
    if (words.length == 1 &&
        !known.contains(text) &&
        !entities.hasAny &&
        (RegExp(r'(.)\1{2,}').hasMatch(text) ||
            RegExp(r'[^aeiouy]{3,}').hasMatch(text))) {
      return true;
    }
    return false;
  }

  bool _has(String text, Iterable<String> cues) =>
      SmartMockTextNormalizer.containsAny(text, cues);
}
