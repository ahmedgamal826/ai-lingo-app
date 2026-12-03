/// Structured Restaurant domain vocabulary and topic coverage.
///
/// Contains common English practice terms only — not live restaurant inventory,
/// prices, or availability.
class RestaurantKnowledge {
  RestaurantKnowledge._();

  static const List<String> greetings = [
    'hi',
    'hello',
    'hey',
    'good morning',
    'good afternoon',
    'good evening',
  ];

  static const List<String> gratitude = [
    'thank',
    'thanks',
    'thank you',
    'appreciate',
  ];

  static const List<String> reservationCues = [
    'reservation',
    'reserve',
    'book a table',
    'book table',
    'table for',
    'want a table',
    'need a table',
    'get a table',
    'reserve a table',
    'make a booking',
    'booking',
    'party of',
    'seats for',
    'seat for',
  ];

  static const List<String> menuCues = [
    'menu',
    'what do you have',
    'what have you got',
    'dishes',
    'specials',
    'what can i order',
    'what meat',
    'meat dishes',
    'serve meat',
  ];

  static const List<String> recommendationCues = [
    'recommend',
    'suggestion',
    'suggest',
    'popular',
    'what should i',
    'best dish',
  ];

  /// Preference / availability phrasing around food (not live inventory claims).
  static const List<String> foodPreferenceCues = [
    'eat meat',
    'want meat',
    'want eat',
    'want to eat',
    'like meat',
    'prefer meat',
    'prefer beef',
    'prefer chicken',
    'prefer lamb',
    'prefer fish',
    'want beef',
    'want chicken',
    'want lamb',
    'want fish',
    'want seafood',
    'like beef',
    'like chicken',
    'like fish',
    'something with meat',
  ];

  static const List<String> meatAvoidanceCues = [
    'don t eat meat',
    'do not eat meat',
    'dont eat meat',
    'no meat',
    'without meat',
    'hate meat',
  ];

  static const List<String> ingredientCues = [
    'ingredient',
    'contain',
    'made of',
    'what is in',
    'what\'s in',
  ];

  static const List<String> dietaryCues = [
    'vegetarian',
    'vegan',
    'gluten free',
    'gluten-free',
    'halal',
    'dairy free',
    'dairy-free',
    'plant based',
    'plant-based',
  ];

  static const List<String> allergyCues = [
    'allergy',
    'allergic',
    'allergies',
    'nut',
    'nuts',
    'peanut',
    'peanuts',
    'shellfish',
    'lactose',
    'intolerance',
    'intolerant',
  ];

  static const List<String> drinkCues = [
    'drink',
    'drinks',
    'beverage',
    'water',
    'juice',
    'coffee',
    'tea',
    'soda',
    'soft drink',
    'wine',
    'beer',
  ];

  static const List<String> takeawayCues = [
    'takeaway',
    'take away',
    'take-out',
    'takeout',
    'to go',
    'for takeaway',
  ];

  static const List<String> deliveryCues = [
    'delivery',
    'deliver',
    'bring to my',
    'home delivery',
  ];

  static const List<String> paymentCues = [
    'bill',
    'check',
    'pay',
    'payment',
    'card',
    'cash',
    'split the bill',
  ];

  static const List<String> complaintCues = [
    'complaint',
    'complain',
    'cold',
    'wrong order',
    'too long',
    'waiting',
    'problem',
    'issue',
    'disappointed',
    'mistake',
  ];

  static const List<String> clarificationCues = [
    'what do you mean',
    'can you repeat',
    'say that again',
    'i don\'t understand',
    'i do not understand',
    'sorry?',
    'pardon',
  ];

  /// Example dish / protein names used only as practice vocabulary (not a real menu).
  static const List<String> practiceFoods = [
    'pizza',
    'pasta',
    'salad',
    'soup',
    'burger',
    'steak',
    'meat',
    'beef',
    'lamb',
    'pork',
    'chicken',
    'turkey',
    'fish',
    'seafood',
    'salmon',
    'risotto',
    'sandwich',
    'dessert',
    'cake',
    'fries',
    'rice',
  ];

  static const List<String> practiceDrinks = [
    'water',
    'juice',
    'coffee',
    'tea',
    'soda',
    'lemonade',
    'wine',
    'beer',
  ];

  static const List<String> cookingStyles = [
    'grilled',
    'fried',
    'baked',
    'roasted',
    'steamed',
  ];

  /// Practice-only dish suggestion from a food preference (not a live menu).
  static String suggestDish(String food) {
    return switch (food.toLowerCase()) {
      'fish' || 'seafood' || 'salmon' =>
        'grilled salmon with lemon and herbs',
      'chicken' => 'grilled chicken with vegetables',
      'beef' || 'steak' || 'meat' => 'grilled steak with roasted potatoes',
      'lamb' => 'lamb chops with herbs',
      'pasta' => 'creamy mushroom pasta',
      'pizza' => 'margherita pizza',
      'salad' => 'mixed green salad with olive oil',
      'soup' => 'tomato soup with bread',
      'burger' => 'a classic beef burger with fries',
      'dessert' || 'cake' => 'a slice of chocolate cake',
      _ => 'a house-style dish with $food',
    };
  }

  static const List<String> topicCoverage = [
    'Reservations and table booking',
    'Number of guests',
    'Dates and reservation times',
    'Menu and food items',
    'Ingredients and dietary preferences',
    'Allergies and food restrictions',
    'Vegetarian and vegan options',
    'Drinks and beverages',
    'Prices and menu questions',
    'Takeaway and delivery',
    'Restaurant services and facilities',
    'Payments and bills',
    'Complaints and problem resolution',
    'Greetings, thanks, and general restaurant conversation',
  ];
}
