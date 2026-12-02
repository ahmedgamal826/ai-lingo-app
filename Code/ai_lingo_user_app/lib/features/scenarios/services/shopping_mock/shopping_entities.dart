class ShoppingEntities {
  const ShoppingEntities({
    this.products = const [],
    this.size,
    this.color,
    this.priceMention,
    this.paymentMethod,
    this.preferences = const [],
  });

  final List<String> products;
  final String? size;
  final String? color;
  final String? priceMention;
  final String? paymentMethod;
  final List<String> preferences;

  bool get hasAny =>
      products.isNotEmpty ||
      size != null ||
      color != null ||
      priceMention != null ||
      paymentMethod != null ||
      preferences.isNotEmpty;
}
