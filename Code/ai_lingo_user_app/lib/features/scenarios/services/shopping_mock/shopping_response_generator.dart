import '../../models/conversation_models.dart';
import '../smart_mock_shared/smart_mock_dialogue.dart';
import '../smart_mock_shared/smart_mock_level.dart';
import 'shopping_entities.dart';
import 'shopping_intents.dart';
import 'shopping_session_context.dart';

class ShoppingResponseGenerator {
  const ShoppingResponseGenerator();

  String generate({
    required ShoppingIntent intent,
    required ShoppingEntities entities,
    required ShoppingSessionContext context,
    required ScenarioConversationProfile profile,
    required String levelLabel,
  }) {
    final level = SmartMockLevel.fromLabel(levelLabel);
    final simple =
        level == SmartMockComplexity.a1 || level == SmartMockComplexity.a2;
    final product = context.currentProduct ?? 'product';

    switch (intent) {
      case ShoppingIntent.greeting:
        return simple
            ? 'Hello. What product are you looking for?'
            : 'Hello! What kind of product would you like to practise shopping for today?';
      case ShoppingIntent.productInquiry:
        if (context.currentProduct == null) return _unknown(context, simple);
        // Offer options before diving into size/color.
        if (context.size == null && context.color == null) {
          context.setPending(
            SmartMockPendingQuestion(
              id: 'product_options',
              expected: SmartMockExpectedAnswer.yesNo,
              entityHint: product,
            ),
          );
          return simple
              ? 'Would you like to see options for $product?'
              : 'Would you like to see size and color options for the $product?';
        }
        if (context.size == null) {
          return _question(
            context,
            'size-$product',
            simple
                ? 'What size $product would you like?'
                : 'What size would you ask for when shopping for the $product?',
          );
        }
        if (context.color == null) {
          return _colorQuestion(context, product, simple);
        }
        return simple
            ? 'You can ask to see the $product in that size and color.'
            : 'Good. You can now practise asking to see the $product in your chosen size and color.';
      case ShoppingIntent.sizeRequest:
        if (context.currentProduct == null) {
          return _question(
            context,
            'product-for-size',
            simple
                ? 'Which product do you need in that size?'
                : 'Which product would you like to ask for in that size?',
          );
        }
        return _colorQuestion(context, product, simple);
      case ShoppingIntent.colorRequest:
        if (context.currentProduct == null) return _unknown(context, simple);
        if (context.size == null) {
          return _question(
            context,
            'size-$product',
            simple
                ? 'What size $product would you like?'
                : 'Which size would you ask for with that color?',
          );
        }
        return simple
            ? 'Good. You can ask: “Can I see this $product in ${context.color}?”'
            : 'Good choice for the practice. Try asking, “Could I see this $product in ${context.color}?”';
      case ShoppingIntent.priceInquiry:
        context.setPending(
          SmartMockPendingQuestion(
            id: 'compare_products',
            expected: SmartMockExpectedAnswer.yesNo,
            entityHint: product,
          ),
        );
        return simple
            ? 'Ask: “How much is this $product?” Would you like help comparing similar products?'
            : 'A natural question is, “How much does this $product cost?” Would you like help comparing similar products?';
      case ShoppingIntent.comparison:
        return simple
            ? 'Ask: “What is the difference between these products?”'
            : 'You could ask, “Could you explain the main differences so I can compare these products?”';
      case ShoppingIntent.discountInquiry:
        return simple
            ? 'Ask: “Is there a discount on this $product?”'
            : 'You can politely ask, “Are there any discounts or offers on this $product?” No real offer is implied.';
      case ShoppingIntent.paymentInquiry:
        if (entities.paymentMethod == null && context.paymentMethod == null) {
          return _question(
            context,
            'payment-choice',
            simple
                ? 'How would you like to practise paying: cash or card?'
                : 'Which payment method would you like to use in this practice conversation?',
          );
        }
        final method = entities.paymentMethod ?? context.paymentMethod!;
        return simple
            ? 'You can say: “Can I pay by $method?”'
            : 'A natural practice phrase is, “Would it be possible to pay by $method?”';
      case ShoppingIntent.returnExchange:
        return simple
            ? 'Ask: “Can I return or exchange this item?”'
            : 'You can ask, “Could you explain the return or exchange policy for this item?” Check the real shop’s policy before acting.';
      case ShoppingIntent.preference:
        if (context.currentProduct == null) return _unknown(context, simple);
        context.setPending(
          SmartMockPendingQuestion(
            id: 'product_options',
            expected: SmartMockExpectedAnswer.yesNo,
            entityHint: product,
          ),
        );
        return simple
            ? 'Would you like to see options for $product?'
            : 'Would you like to see size and color options that match that preference?';
      case ShoppingIntent.gratitude:
        return simple
            ? 'You are welcome.'
            : 'You’re welcome. Let me know what shopping phrase you would like to practise next.';
      case ShoppingIntent.affirmation:
        return _affirmationReply(context, simple);
      case ShoppingIntent.rejection:
        return _rejectionReply(context, simple);
      case ShoppingIntent.clarification:
        return simple
            ? 'Please tell me the product you want.'
            : 'Of course. Please tell me which product you are looking for, and we can practise one step at a time.';
      case ShoppingIntent.unknown:
        return _unknown(context, simple);
    }
  }

  String _affirmationReply(ShoppingSessionContext context, bool simple) {
    final pending = context.lastResolvedPending;
    final product = pending?.entityHint ?? context.currentProduct ?? 'product';
    if (pending?.id == 'product_options') {
      context.awaiting = ShoppingAwaiting.size;
      return _question(
        context,
        'size-$product',
        simple
            ? 'Great. What size $product would you like?'
            : 'Perfect. What size would you ask for, and which color do you prefer?',
      );
    }
    if (pending?.id == 'compare_products') {
      return simple
          ? 'Okay. Ask: “What is the difference between these products?”'
          : 'Sure — you could ask, “Could you explain the main differences so I can compare these products?”';
    }
    return simple
        ? 'Okay. What else would you like?'
        : 'Sounds good. What shopping phrase would you like to practise next?';
  }

  String _rejectionReply(ShoppingSessionContext context, bool simple) {
    final pending = context.lastResolvedPending;
    if (pending?.id == 'product_options' || pending?.id == 'compare_products') {
      return simple
          ? 'No problem. What else are you looking for?'
          : 'No problem. What else would you like to practise shopping for?';
    }
    return simple
        ? 'Okay. What would you like instead?'
        : 'Understood. What would you prefer to look at instead?';
  }

  String _colorQuestion(
    ShoppingSessionContext context,
    String product,
    bool simple,
  ) {
    if (context.color != null) {
      return simple
          ? 'You can ask for the $product in ${context.color}.'
          : 'Good. Practise asking whether the $product comes in ${context.color}.';
    }
    return _question(
      context,
      'color-$product',
      simple
          ? 'What color would you like?'
          : 'Which color would you prefer for the $product?',
    );
  }

  String _unknown(ShoppingSessionContext context, bool simple) {
    final pending = context.pendingQuestion;
    if (pending?.id == 'product_options') {
      final product = pending?.entityHint ?? context.currentProduct ?? 'it';
      return simple
          ? 'Would you like to see options for $product?'
          : 'Would you like to see size and color options for the $product?';
    }
    if (pending?.id == 'compare_products') {
      return simple
          ? 'Would you like help comparing similar products?'
          : 'Would you like help comparing similar products, or something else?';
    }
    return simple
        ? 'Could you tell me which product you are looking for?'
        : 'I didn’t quite understand. Could you tell me which product you are looking for?';
  }

  String _question(ShoppingSessionContext context, String id, String text) {
    if (!context.askedQuestionIds.add(id)) {
      context.currentQuestionHint = null;
      return 'Thank you. I have noted your choice.';
    }
    context.currentQuestionHint = id;
    return text;
  }
}
