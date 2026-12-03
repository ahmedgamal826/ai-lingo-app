import '../smart_mock_shared/smart_mock_dialogue.dart';
import '../smart_mock_shared/smart_mock_text_normalizer.dart';
import 'shopping_entities.dart';
import 'shopping_intents.dart';
import 'shopping_knowledge.dart';
import 'shopping_session_context.dart';

class ShoppingIntentDetector {
  const ShoppingIntentDetector();

  ShoppingIntent detect({
    required String rawMessage,
    required ShoppingEntities entities,
    required ShoppingSessionContext context,
  }) {
    final text = SmartMockTextNormalizer.normalize(rawMessage);
    if (SmartMockTextNormalizer.isLowSignal(rawMessage)) {
      return ShoppingIntent.unknown;
    }

    // Resolve pending AI questions before isolated keyword matching.
    final pending = context.pendingQuestion;
    if (pending != null) {
      if (pending.expected == SmartMockExpectedAnswer.yesNo ||
          pending.expected == SmartMockExpectedAnswer.choice) {
        final polarity = SmartMockDialogue.polarityOf(rawMessage);
        if (polarity == SmartMockPolarity.affirmative &&
            SmartMockDialogue.isMostlyPolar(rawMessage)) {
          return ShoppingIntent.affirmation;
        }
        if (polarity == SmartMockPolarity.negative &&
            SmartMockDialogue.isMostlyPolar(rawMessage)) {
          return ShoppingIntent.rejection;
        }
      }
    }

    if (isGibberish(text, entities)) {
      return ShoppingIntent.unknown;
    }
    if (_has(text, ShoppingKnowledge.gratitude)) {
      return ShoppingIntent.gratitude;
    }
    if (_has(text, ShoppingKnowledge.clarificationCues)) {
      return ShoppingIntent.clarification;
    }
    if (text.split(' ').length <= 4 &&
        _has(text, ShoppingKnowledge.greetings)) {
      return ShoppingIntent.greeting;
    }
    if (_has(text, ShoppingKnowledge.returnExchangeCues)) {
      return ShoppingIntent.returnExchange;
    }
    if (_has(text, ShoppingKnowledge.discountCues)) {
      return ShoppingIntent.discountInquiry;
    }
    if (_has(text, ShoppingKnowledge.paymentCues) ||
        entities.paymentMethod != null ||
        (context.awaiting == ShoppingAwaiting.paymentChoice &&
            entities.paymentMethod != null)) {
      return ShoppingIntent.paymentInquiry;
    }
    if (_has(text, ShoppingKnowledge.comparisonCues) ||
        entities.products.length > 1) {
      return ShoppingIntent.comparison;
    }
    if (_has(text, ShoppingKnowledge.priceCues) ||
        entities.priceMention != null) {
      return ShoppingIntent.priceInquiry;
    }
    if (entities.size != null ||
        _has(text, ShoppingKnowledge.sizeCues) ||
        context.awaiting == ShoppingAwaiting.size) {
      return ShoppingIntent.sizeRequest;
    }
    if (entities.color != null ||
        _has(text, ShoppingKnowledge.colorCues) ||
        context.awaiting == ShoppingAwaiting.color) {
      return ShoppingIntent.colorRequest;
    }
    if (entities.preferences.isNotEmpty) {
      return ShoppingIntent.preference;
    }
    if (entities.products.isNotEmpty ||
        _has(text, ShoppingKnowledge.productCues) ||
        context.awaiting == ShoppingAwaiting.product) {
      return ShoppingIntent.productInquiry;
    }
    return ShoppingIntent.unknown;
  }

  bool isGibberish(String text, ShoppingEntities entities) {
    if (text.isEmpty) return true;
    final words = text.split(' ');
    final known = <String>{
      ...ShoppingKnowledge.greetings,
      ...ShoppingKnowledge.products,
      ...ShoppingKnowledge.sizes,
      ...ShoppingKnowledge.colors,
      ...ShoppingKnowledge.paymentMethods,
      'i',
      'a',
      'an',
      'is',
      'are',
      'it',
      'this',
      'that',
      'the',
      'for',
      'to',
      'with',
      'and',
      'or',
      'want',
      'need',
      'have',
      'yes',
      'no',
      'yeah',
      'yep',
      'nope',
      'sure',
      'ok',
      'okay',
    };
    if (words.any(
      (word) => word.length >= 4 && !RegExp(r'[aeiouy]').hasMatch(word),
    )) {
      return true;
    }
    if (words.length == 1 &&
        !known.contains(text) &&
        !entities.hasAny &&
        (text.length <= 4 ||
            RegExp(r'(.)\1{2,}').hasMatch(text) ||
            RegExp(r'[^aeiouy]{3,}').hasMatch(text))) {
      return true;
    }
    return false;
  }

  bool _has(String text, Iterable<String> cues) =>
      SmartMockTextNormalizer.containsAny(text, cues);
}
