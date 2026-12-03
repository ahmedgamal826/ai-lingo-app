import 'package:cloud_firestore/cloud_firestore.dart';

import 'leaderboard_service.dart';

/// Builds public-only `leaderboard/{uid}` payloads for Spark-compatible
/// client upserts (same trust model as existing `users.Points` increments).
///
/// Never includes `email`, `settings`, or other private profile fields.
class LeaderboardPublicWrite {
  LeaderboardPublicWrite._();

  static const String sourceQuizSubmit = 'quiz_submit';
  static const String sourceRegistration = 'registration';

  /// True when [existingWeekStart] falls on the same local Monday as [now].
  static bool isSameLocalWeek(DateTime? existingWeekStart, DateTime now) {
    if (existingWeekStart == null) return false;
    final current = LeaderboardService.startOfWeek(now);
    final existing = LeaderboardService.startOfWeek(existingWeekStart);
    return existing.year == current.year &&
        existing.month == current.month &&
        existing.day == current.day;
  }

  static DateTime? weekStartFromData(Map<String, dynamic>? data) {
    if (data == null) return null;
    final raw = data['weekStart'];
    if (raw is Timestamp) return raw.toDate();
    if (raw is DateTime) return raw;
    return null;
  }

  /// Public fields only for a brand-new learner (zeros; hidden until first quiz).
  static Map<String, dynamic> registrationPayload({
    required String uid,
    required String displayName,
    DateTime? now,
  }) {
    final weekStart = LeaderboardService.startOfWeek(now ?? DateTime.now());
    return {
      'userId': uid,
      'displayName': displayName.trim().isEmpty ? 'Learner' : displayName.trim(),
      'role': 'user',
      'totalPoints': 0,
      'totalQuizCount': 0,
      'weeklyPoints': 0,
      'weeklyQuizCount': 0,
      'weekStart': Timestamp.fromDate(weekStart),
      'updatedAt': FieldValue.serverTimestamp(),
      'source': sourceRegistration,
    };
  }

  /// Merge payload after a **new** quiz attempt (caller must enforce once-only).
  ///
  /// When [sameWeek] is false, weekly counters reset to this attempt's values.
  static Map<String, dynamic> quizSubmitPayload({
    required String uid,
    required String displayName,
    required int earnedPoints,
    required bool sameWeek,
    DateTime? now,
  }) {
    final weekStart = LeaderboardService.startOfWeek(now ?? DateTime.now());
    final safePoints = earnedPoints < 0 ? 0 : earnedPoints;
    return {
      'userId': uid,
      'displayName': displayName.trim().isEmpty ? 'Learner' : displayName.trim(),
      'role': 'user',
      'totalPoints': FieldValue.increment(safePoints),
      'totalQuizCount': FieldValue.increment(1),
      if (sameWeek) ...{
        'weeklyPoints': FieldValue.increment(safePoints),
        'weeklyQuizCount': FieldValue.increment(1),
      } else ...{
        'weeklyPoints': safePoints,
        'weeklyQuizCount': 1,
      },
      'weekStart': Timestamp.fromDate(weekStart),
      'updatedAt': FieldValue.serverTimestamp(),
      'source': sourceQuizSubmit,
    };
  }
}
