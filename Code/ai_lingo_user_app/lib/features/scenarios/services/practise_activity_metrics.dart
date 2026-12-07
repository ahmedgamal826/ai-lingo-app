import '../models/practise_session_models.dart';

/// Pure helpers for Home / Progress practice aggregates.
///
/// Conversation rule: a session counts when it has real practice evidence —
/// either enough messages (`messageCount >= 2`) **or** a persisted evaluation
/// (covers older docs where `messageCount` was missing).
/// Empty shells with neither messages nor evaluation are excluded.
///
/// Minutes / streak / conversation count use that evidence even if the learner
/// left without tapping End & evaluate. Average scores still require a saved
/// evaluation on a completed session.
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

  /// Counts real practice conversations for Home / Progress.
  ///
  /// Includes in-progress sessions with enough chat evidence so leaving
  /// without End & evaluate still reflects practice work.
  static bool isCountableConversation(PractiseSessionRecord session) {
    return isMeaningfulSession(session);
  }

  /// Valid overall scores only — never treat missing/`--` as zero.
  static int? validOverallScore(PractiseSessionRecord session) {
    final evaluation = session.evaluation;
    if (!_isValidEvaluation(evaluation)) return null;
    final overall = evaluation!['overallScore'];
    if (overall is! num) return null;
    return overall.round().clamp(0, 100);
  }

  /// Valid category score from a persisted evaluation map.
  static int? validCategoryScore(
    PractiseSessionRecord session,
    String fieldName,
  ) {
    final evaluation = session.evaluation;
    if (!_isValidEvaluation(evaluation)) return null;
    final raw = evaluation![fieldName];
    if (raw is! num) return null;
    return raw.round().clamp(0, 100);
  }

  static bool _isValidEvaluation(Map<String, dynamic>? evaluation) {
    if (evaluation == null || evaluation.isEmpty) return false;
    final status = (evaluation['evaluationStatus'] as String?)?.toLowerCase();
    if (status == 'insufficientdata' || status == 'insufficient_data') {
      return false;
    }
    if (evaluation['hasSufficientEvidence'] == false) return false;
    return true;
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

  /// Monday 00:00 local → next Monday 00:00 (same convention as Leaderboard).
  static DateTime startOfWeek(DateTime date) {
    final day = DateTime(date.year, date.month, date.day);
    return day.subtract(Duration(days: day.weekday - DateTime.monday));
  }

  /// Estimated practice minutes for a session from timestamps.
  ///
  /// No persisted `durationSeconds` field exists today; this is the shared
  /// Home/Progress estimate (clamped 1–60) from start → end timestamps.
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

  /// Seven Mon–Sun minute totals for the week that contains [now].
  static List<int> weeklyMinutesByDay(
    Iterable<PractiseSessionRecord> sessions, {
    DateTime? now,
  }) {
    final clock = now ?? DateTime.now();
    final weekStart = startOfWeek(clock);
    final totals = List<int>.filled(7, 0);
    for (final session in sessions) {
      if (!isMeaningfulSession(session)) continue;
      final day = activityDay(session);
      final offset = day.difference(weekStart).inDays;
      if (offset < 0 || offset > 6) continue;
      totals[offset] += estimatedMinutes(session);
    }
    return totals;
  }

  static int minutesInWeekRange(
    Iterable<PractiseSessionRecord> sessions, {
    required DateTime weekStart,
  }) {
    final weekEnd = weekStart.add(const Duration(days: 7));
    var total = 0;
    var hadActivity = false;
    for (final session in sessions) {
      if (!isMeaningfulSession(session)) continue;
      final at =
          session.completedAt ?? session.lastMessageAt ?? session.updatedAt;
      if (at.isBefore(weekStart) || !at.isBefore(weekEnd)) continue;
      hadActivity = true;
      total += estimatedMinutes(session);
    }
    return hadActivity ? total : 0;
  }

  static bool weekHasActivity(
    Iterable<PractiseSessionRecord> sessions, {
    required DateTime weekStart,
  }) {
    final weekEnd = weekStart.add(const Duration(days: 7));
    for (final session in sessions) {
      if (!isMeaningfulSession(session)) continue;
      final at =
          session.completedAt ?? session.lastMessageAt ?? session.updatedAt;
      if (!at.isBefore(weekStart) && at.isBefore(weekEnd)) return true;
    }
    return false;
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
    final weekStart = startOfWeek(clock);
    final previousWeekStart = weekStart.subtract(const Duration(days: 7));
    final daily = weeklyMinutesByDay(sessions, now: clock);
    final previousHad =
        weekHasActivity(sessions, weekStart: previousWeekStart);
    final previousTotal = previousHad
        ? minutesInWeekRange(sessions, weekStart: previousWeekStart)
        : 0;

    var completed = 0;
    var inProgress = 0;
    var scoreSum = 0;
    var scored = 0;
    var grammarSum = 0;
    var grammarCount = 0;
    var vocabularySum = 0;
    var vocabularyCount = 0;
    var conversationSum = 0;
    var conversationCount = 0;

    for (final session in sessions) {
      if (isCountableConversation(session)) {
        completed += 1;
        // Use saved evaluation scores even if Continue Learning reopened the
        // session (status back to inProgress while evaluation map remains).
        final overall = validOverallScore(session);
        if (overall != null) {
          scoreSum += overall;
          scored += 1;
        }
        final grammar = validCategoryScore(session, 'grammarScore');
        if (grammar != null) {
          grammarSum += grammar;
          grammarCount += 1;
        }
        final vocabulary = validCategoryScore(session, 'vocabularyScore');
        if (vocabulary != null) {
          vocabularySum += vocabulary;
          vocabularyCount += 1;
        }
        final conversation = validCategoryScore(session, 'conversationScore');
        if (conversation != null) {
          conversationSum += conversation;
          conversationCount += 1;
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
      weekStart: weekStart,
      weeklyMinutesByDay: daily,
      previousWeekMinutes: previousTotal,
      previousWeekHadActivity: previousHad,
      averageGrammarScore:
          grammarCount == 0 ? null : (grammarSum / grammarCount).round(),
      averageVocabularyScore: vocabularyCount == 0
          ? null
          : (vocabularySum / vocabularyCount).round(),
      averageConversationScore: conversationCount == 0
          ? null
          : (conversationSum / conversationCount).round(),
      grammarScoredEvaluations: grammarCount,
      vocabularyScoredEvaluations: vocabularyCount,
      conversationScoredEvaluations: conversationCount,
    );
  }
}
