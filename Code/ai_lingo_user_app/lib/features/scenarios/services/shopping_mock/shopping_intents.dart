enum ShoppingIntent {
  greeting,
  productInquiry,
  sizeRequest,
  colorRequest,
  priceInquiry,
  comparison,
  discountInquiry,
  paymentInquiry,
  returnExchange,
  preference,
  gratitude,
  clarification,
  /// Short yes / sure / okay answering a pending AI question.
  affirmation,
  /// Short no / no thanks answering a pending AI question.
  rejection,
  unknown,
}
