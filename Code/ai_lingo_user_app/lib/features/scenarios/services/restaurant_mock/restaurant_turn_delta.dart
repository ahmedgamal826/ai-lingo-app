/// How a single reservation field changed in the current turn.
enum EntityChangeKind { none, added, repeated, corrected }

/// Diff of reservation-related fields for the latest user turn.
class ReservationTurnDelta {
  const ReservationTurnDelta({
    this.guestCount = EntityChangeKind.none,
    this.date = EntityChangeKind.none,
    this.time = EntityChangeKind.none,
    this.isCorrectionPhrase = false,
  });

  final EntityChangeKind guestCount;
  final EntityChangeKind date;
  final EntityChangeKind time;
  final bool isCorrectionPhrase;

  bool get hasCorrection =>
      guestCount == EntityChangeKind.corrected ||
      date == EntityChangeKind.corrected ||
      time == EntityChangeKind.corrected ||
      isCorrectionPhrase && hasAnyMention;

  bool get hasAnyMention =>
      guestCount != EntityChangeKind.none ||
      date != EntityChangeKind.none ||
      time != EntityChangeKind.none;

  bool get hasNewOrCorrected =>
      guestCount == EntityChangeKind.added ||
      guestCount == EntityChangeKind.corrected ||
      date == EntityChangeKind.added ||
      date == EntityChangeKind.corrected ||
      time == EntityChangeKind.added ||
      time == EntityChangeKind.corrected;

  /// User only restated already-known reservation details.
  bool get isPureRepeat {
    if (!hasAnyMention) return false;
    if (hasNewOrCorrected) return false;
    return guestCount != EntityChangeKind.added &&
        date != EntityChangeKind.added &&
        time != EntityChangeKind.added;
  }
}
