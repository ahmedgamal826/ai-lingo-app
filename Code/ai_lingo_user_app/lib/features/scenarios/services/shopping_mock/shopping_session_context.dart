import 'shopping_entities.dart';
import 'shopping_intents.dart';

enum ShoppingAwaiting { none, product, size, color, paymentChoice }

class ShoppingSessionContext {
  ShoppingAwaiting awaiting = ShoppingAwaiting.none;
  ShoppingIntent? lastIntent;
  String? currentQuestionHint;

  final List<String> products = [];
  String? size;
  String? color;
  String? paymentMethod;
  String? priceMention;
  final List<String> preferences = [];
  final Set<String> askedQuestionIds = {};
  int turnCount = 0;

  String? get currentProduct => products.isEmpty ? null : products.last;

  void applyTurn({
    required ShoppingIntent intent,
    required ShoppingEntities entities,
    required String rawMessage,
  }) {
    turnCount++;
    lastIntent = intent;
    if (intent == ShoppingIntent.unknown ||
        intent == ShoppingIntent.clarification ||
        intent == ShoppingIntent.greeting ||
        intent == ShoppingIntent.gratitude) {
      return;
    }

    for (final product in entities.products) {
      _add(products, product);
    }
    size = entities.size ?? size;
    color = entities.color ?? color;
    paymentMethod = entities.paymentMethod ?? paymentMethod;
    priceMention = entities.priceMention ?? priceMention;
    for (final preference in entities.preferences) {
      _add(preferences, preference);
    }

    switch (intent) {
      case ShoppingIntent.productInquiry:
        awaiting = currentProduct == null
            ? ShoppingAwaiting.product
            : size == null
            ? ShoppingAwaiting.size
            : color == null
            ? ShoppingAwaiting.color
            : ShoppingAwaiting.none;
      case ShoppingIntent.sizeRequest:
        awaiting = currentProduct == null
            ? ShoppingAwaiting.product
            : color == null
            ? ShoppingAwaiting.color
            : ShoppingAwaiting.none;
      case ShoppingIntent.colorRequest:
        awaiting = currentProduct == null
            ? ShoppingAwaiting.product
            : size == null
            ? ShoppingAwaiting.size
            : ShoppingAwaiting.none;
      case ShoppingIntent.paymentInquiry:
        awaiting = paymentMethod == null
            ? ShoppingAwaiting.paymentChoice
            : ShoppingAwaiting.none;
      case ShoppingIntent.priceInquiry:
      case ShoppingIntent.comparison:
      case ShoppingIntent.discountInquiry:
      case ShoppingIntent.returnExchange:
      case ShoppingIntent.preference:
        awaiting = currentProduct == null ? ShoppingAwaiting.product : awaiting;
      case ShoppingIntent.greeting:
      case ShoppingIntent.gratitude:
      case ShoppingIntent.clarification:
      case ShoppingIntent.unknown:
        break;
    }
  }

  void _add(List<String> target, String value) {
    if (value.isNotEmpty && !target.contains(value)) target.add(value);
  }
}
