import '../models/practise_session_models.dart';

/// Pure helpers for Home / Progress practice aggregates.
///
/// Conversation rule: a unique completed session counts when it has real
/// practice evidence — either enough messages (`messageCount >= 2`) **or** a
/// persisted evaluation (covers older docs where `messageCount` was missing).
/// Empty completed shells with neither messages nor evaluation are excluded.
class PractiseActivityMetrics {
  PractiseActivityMetrics._();

  static const int meaningfulMessageThreshold = 2;
  static const int maxCountedMinutesPerSession = 60;

  static bool isMeaningfulSession(PractiseSessionRecord session) {
    if (session.messageCount >= meaningfulMessageThreshold) return true;
    // Older / partially written docs often omit messageCount but still store
    // a real evaluation after the learner finished the conversation.
    return session.evaluation != null && session.evaluation!.isNotEmpty;
  }

  static bool isCountableConversation(PractiseSessionRecord session) {
    return session.isCompleted && isMeaningfulSession(session);
  }

  /// Valid overall scores only — never treat missing/`--` as zero.
  static int? validOverallScore(PractiseSessionRecord session) {
    final evaluation = session.evaluation;
    if (evaluation == null) return null;
    final status = (evaluation['evaluationStatus'] as String?)?.toLowerCase();
    if (status == 'insufficientdata' || status == 'insufficient_data') {
      return null;
    }
    if (evaluation['hasSufficientEvidence'] == false) return null;
    final overall = evaluation['overallScore'];
    if (overall is! num) return null;
    return overall.round().clamp(0, 100);
  }

  static DateTime activityDay(PractiseSessionRecord session) {
    final at =
        session.completedAt ?? session.lastMessageAt ?? session.updatedAt;
    return DateTime(at.year, at.month, at.day);
  }

  static bool isOnLocalDay(PractiseSessionRecord session, DateTime day) {
    final start = DateTime(day.year, day.month, day.day);
    final end = start.add(const Duration(days: 1));
    final at =
        session.completedAt ?? session.lastMessageAt ?? session.updatedAt;
    return !at.isBefore(start) && at.isBefore(end);
  }

  /// Estimated practice minutes for a session from timestamps.
  static int estimatedMinutes(PractiseSessionRecord session) {
    if (!isMeaningfulSession(session)) return 0;
    final end =
        session.completedAt ?? session.lastMessageAt ?? session.updatedAt;
    var mins = end.difference(session.startedAt).inMinutes;
    if (mins < 1) mins = 1;
    if (mins > maxCountedMinutesPerSession) {
      mins = maxCountedMinutesPerSession;
    }
    return mins;
  }

  static int minutesOnLocalDay(
    Iterable<PractiseSessionRecord> sessions,
    DateTime now,
  ) {
    final day = DateTime(now.year, now.month, now.day);
    var total = 0;
    for (final session in sessions) {
      if (!isOnLocalDay(session, day)) continue;
      if (!isMeaningfulSession(session)) continue;
      total += estimatedMinutes(session);
    }
    return total;
  }

  /// Consecutive local days with meaningful practice ending today or yesterday.
  static int streakDays(
    Iterable<PractiseSessionRecord> sessions, {
    DateTime? now,
  }) {
    final clock = now ?? DateTime.now();
    final today = DateTime(clock.year, clock.month, clock.day);
    final practicedDays = <DateTime>{};
    for (final session in sessions) {
      if (!isMeaningfulSession(session)) continue;
      practicedDays.add(activityDay(session));
    }
    if (practicedDays.isEmpty) return 0;

    var cursor = today;
    if (!practicedDays.contains(today)) {
      final yesterday = today.subtract(const Duration(days: 1));
      if (!practicedDays.contains(yesterday)) return 0;
      cursor = yesterday;
    }

    var streak = 0;
    while (practicedDays.contains(cursor)) {
      streak += 1;
      cursor = cursor.subtract(const Duration(days: 1));
    }
    return streak;
  }

  static int progressPercent({
    required int minutesDone,
    required int minutesGoal,
  }) {
    if (minutesGoal <= 0) return 0;
    return ((minutesDone * 100) / minutesGoal).round().clamp(0, 100);
  }

  static double progressFraction({
    required int minutesDone,
    required int minutesGoal,
  }) {
    if (minutesGoal <= 0) return 0;
    return (minutesDone / minutesGoal).clamp(0.0, 1.0);
  }

  static PractiseStatsSnapshot aggregate(
    Iterable<PractiseSessionRecord> sessions, {
    DateTime? now,
  }) {
    final clock = now ?? DateTime.now();
    var completed = 0;
    var inProgress = 0;
    var scoreSum = 0;
    var scored = 0;

    for (final session in sessions) {
      if (session.isCompleted) {
        if (!isCountableConversation(session)) {
          continue;
        }
        completed += 1;
        final overall = validOverallScore(session);
        if (overall != null) {
          scoreSum += overall;
          scored += 1;
        }
      } else if (session.isInProgress) {
        inProgress += 1;
      }
    }

    return PractiseStatsSnapshot(
      completedSessions: completed,
      averageScorePercent: scored == 0 ? 0 : (scoreSum / scored).round(),
      inProgressSessions: inProgress,
      scoredEvaluations: scored,
      minutesToday: minutesOnLocalDay(sessions, clock),
      streakDays: streakDays(sessions, now: clock),
    );
  }
}
