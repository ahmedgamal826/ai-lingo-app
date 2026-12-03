/// Local Restaurant intents for the scenario-aware mock partner.
enum RestaurantIntent {
  greeting,
  reservationRequest,
  reservationPartySize,
  reservationDate,
  reservationTime,
  menuInquiry,
  foodRecommendation,
  ingredientInquiry,
  dietaryRestriction,
  allergyInquiry,
  drinkInquiry,
  takeawayRequest,
  deliveryInquiry,
  paymentInquiry,
  complaint,
  gratitude,
  clarification,
  /// Short yes / sure / okay answering a pending AI question.
  affirmation,
  /// Short no / no thanks answering a pending AI question.
  rejection,
  /// Short choice answer (grilled / fried / beef / …) for a pending question.
  choiceAnswer,
  unknown,
}
