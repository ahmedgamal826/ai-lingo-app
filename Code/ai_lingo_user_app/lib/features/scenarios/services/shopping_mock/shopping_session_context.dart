import '../smart_mock_shared/smart_mock_dialogue.dart';
import 'shopping_entities.dart';
import 'shopping_intents.dart';

enum ShoppingAwaiting { none, product, size, color, paymentChoice }

class ShoppingSessionContext {
  ShoppingAwaiting awaiting = ShoppingAwaiting.none;
  ShoppingIntent? lastIntent;
  String? currentQuestionHint;

  /// Question the AI just asked that expects a short contextual answer.
  SmartMockPendingQuestion? pendingQuestion;

  /// Pending question resolved by the latest affirmation / rejection.
  SmartMockPendingQuestion? lastResolvedPending;

  SmartMockPolarity lastPolarity = SmartMockPolarity.none;

  final List<String> products = [];
  String? size;
  String? color;
  String? paymentMethod;
  String? priceMention;
  final List<String> preferences = [];
  final Set<String> askedQuestionIds = {};
  int turnCount = 0;

  String? get currentProduct => products.isEmpty ? null : products.last;

  void setPending(SmartMockPendingQuestion question) {
    pendingQuestion = question;
  }

  void clearPending() {
    pendingQuestion = null;
  }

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
      case ShoppingIntent.affirmation:
      case ShoppingIntent.rejection:
        lastResolvedPending = pendingQuestion;
        lastPolarity = SmartMockDialogue.polarityOf(rawMessage);
        if (intent == ShoppingIntent.affirmation &&
            pendingQuestion?.id == 'product_options') {
          awaiting = size == null
              ? ShoppingAwaiting.size
              : color == null
              ? ShoppingAwaiting.color
              : ShoppingAwaiting.none;
        }
        pendingQuestion = null;
      case ShoppingIntent.productInquiry:
        awaiting = currentProduct == null
            ? ShoppingAwaiting.product
            : size == null
            ? ShoppingAwaiting.size
            : color == null
            ? ShoppingAwaiting.color
            : ShoppingAwaiting.none;
        _clearResolvedPolarity();
      case ShoppingIntent.sizeRequest:
        awaiting = currentProduct == null
            ? ShoppingAwaiting.product
            : color == null
            ? ShoppingAwaiting.color
            : ShoppingAwaiting.none;
        _clearResolvedPolarity();
      case ShoppingIntent.colorRequest:
        awaiting = currentProduct == null
            ? ShoppingAwaiting.product
            : size == null
            ? ShoppingAwaiting.size
            : ShoppingAwaiting.none;
        _clearResolvedPolarity();
      case ShoppingIntent.paymentInquiry:
        awaiting = paymentMethod == null
            ? ShoppingAwaiting.paymentChoice
            : ShoppingAwaiting.none;
        _clearResolvedPolarity();
      case ShoppingIntent.priceInquiry:
      case ShoppingIntent.comparison:
      case ShoppingIntent.discountInquiry:
      case ShoppingIntent.returnExchange:
      case ShoppingIntent.preference:
        awaiting = currentProduct == null ? ShoppingAwaiting.product : awaiting;
        _clearResolvedPolarity();
      case ShoppingIntent.greeting:
      case ShoppingIntent.gratitude:
      case ShoppingIntent.clarification:
      case ShoppingIntent.unknown:
        break;
    }
  }

  void _clearResolvedPolarity() {
    lastResolvedPending = null;
    lastPolarity = SmartMockPolarity.none;
  }

  void _add(List<String> target, String value) {
    if (value.isNotEmpty && !target.contains(value)) target.add(value);
  }
}
