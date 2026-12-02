/// Entities extracted from a Restaurant practice utterance.
class RestaurantEntities {
  const RestaurantEntities({
    this.guestCount,
    this.dateExpression,
    this.timeExpression,
    this.foods = const [],
    this.drinks = const [],
    this.dietaryPreferences = const [],
    this.allergies = const [],
  });

  final int? guestCount;
  final String? dateExpression;
  final String? timeExpression;
  final List<String> foods;
  final List<String> drinks;
  final List<String> dietaryPreferences;
  final List<String> allergies;

  bool get hasAny =>
      guestCount != null ||
      (dateExpression != null && dateExpression!.isNotEmpty) ||
      (timeExpression != null && timeExpression!.isNotEmpty) ||
      foods.isNotEmpty ||
      drinks.isNotEmpty ||
      dietaryPreferences.isNotEmpty ||
      allergies.isNotEmpty;
}
