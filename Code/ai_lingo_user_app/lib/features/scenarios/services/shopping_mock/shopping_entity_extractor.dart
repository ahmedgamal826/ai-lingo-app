import '../smart_mock_shared/smart_mock_text_normalizer.dart';
import 'shopping_entities.dart';
import 'shopping_knowledge.dart';

class ShoppingEntityExtractor {
  const ShoppingEntityExtractor();

  ShoppingEntities extract(String rawMessage) {
    final text = SmartMockTextNormalizer.normalize(rawMessage);
    final products = _listed(text, ShoppingKnowledge.products);
    final size = _first(text, ShoppingKnowledge.sizes);
    final color = _first(text, ShoppingKnowledge.colors);
    final paymentMethod = _first(text, ShoppingKnowledge.paymentMethods);
    final price = RegExp(
      r'(?:[$€£]\s?\d+(?:[.,]\d{1,2})?|\b\d+(?:[.,]\d{1,2})?\s?(?:dollars?|euros?|pounds?|egp|usd)\b)',
    ).firstMatch(text);
    final preferences = <String>[];
    for (final cue in ShoppingKnowledge.preferenceCues) {
      if (_contains(text, cue)) preferences.add(cue);
    }

    return ShoppingEntities(
      products: products,
      size: size,
      color: color,
      priceMention: price?.group(0),
      paymentMethod: paymentMethod,
      preferences: preferences,
    );
  }

  String? _first(String text, Iterable<String> values) {
    for (final value in values) {
      if (_contains(text, value)) return value;
    }
    return null;
  }

  List<String> _listed(String text, Iterable<String> values) {
    final found = <String>[];
    for (final value in values) {
      if (_contains(text, value) && !found.contains(value)) found.add(value);
    }
    return found;
  }

  bool _contains(String text, String value) =>
      RegExp('(?:^|\\s)${RegExp.escape(value)}(?:\$|\\s)').hasMatch(text);
}
