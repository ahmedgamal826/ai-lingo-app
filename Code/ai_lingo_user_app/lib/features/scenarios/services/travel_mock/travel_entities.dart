class TravelEntities {
  const TravelEntities({
    this.destination,
    this.dateExpression,
    this.duration,
    this.transportMode,
    this.hotelNeed,
    this.landmarks = const [],
    this.luggageNotes = const [],
  });

  final String? destination;
  final String? dateExpression;
  final String? duration;
  final String? transportMode;
  final bool? hotelNeed;
  final List<String> landmarks;
  final List<String> luggageNotes;

  bool get hasAny =>
      destination != null ||
      dateExpression != null ||
      duration != null ||
      transportMode != null ||
      hotelNeed != null ||
      landmarks.isNotEmpty ||
      luggageNotes.isNotEmpty;
}
