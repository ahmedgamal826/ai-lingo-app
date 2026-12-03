import 'package:flutter/foundation.dart';

import '../../scenarios/models/practise_session_models.dart';

/// In-memory learner progress cache shared by Home and Progress.
///
/// Scoped to the authenticated UID. Values come from Firestore-backed
/// aggregates only — never fabricated placeholders.
class LearnerProgressService extends ChangeNotifier {
  LearnerProgressService._();

  static final LearnerProgressService instance = LearnerProgressService._();

  String? _uid;
  PractiseStatsSnapshot? lastSnapshot;
  bool hasPracticeCache = false;
  bool hasWordsCache = false;
  bool hasProfileCache = false;

  int streakDays = 0;
  int minutesDone = 0;
  int minutesGoal = 15;
  int conversationsCompleted = 0;
  int wordsSaved = 0;
  int averageScorePercent = 0;
  int leaderboardRank = 0;

  String? levelLabel;
  String? levelCode;
  DateTime? learningSince;
  DateTime? cachedAt;

  String? get cachedUid => _uid;

  int get progressPercent {
    if (minutesGoal <= 0) return 0;
    return ((minutesDone * 100) / minutesGoal).round().clamp(0, 100);
  }

  String get streakLabel => '🔥 $streakDays-day streak';

  /// Binds cache to [uid]. Clears when the account changes.
  void bindUid(String? uid) {
    final next = (uid == null || uid.isEmpty) ? null : uid;
    if (_uid == next) return;
    clear();
    _uid = next;
  }

  /// Clears all cached statistics (logout / account switch).
  void clear() {
    _uid = null;
    lastSnapshot = null;
    hasPracticeCache = false;
    hasWordsCache = false;
    hasProfileCache = false;
    streakDays = 0;
    minutesDone = 0;
    conversationsCompleted = 0;
    wordsSaved = 0;
    averageScorePercent = 0;
    leaderboardRank = 0;
    levelLabel = null;
    levelCode = null;
    learningSince = null;
    cachedAt = null;
    notifyListeners();
  }

  /// Parses profile values like `30 min` into the daily minute goal.
  void applyDailyGoalLabel(String dailyGoal) {
    final match = RegExp(r'(\d+)').firstMatch(dailyGoal);
    if (match == null) return;
    final parsed = int.tryParse(match.group(1)!);
    if (parsed == null || parsed <= 0) return;
    if (minutesGoal == parsed) return;
    minutesGoal = parsed;
    notifyListeners();
  }

  /// Syncs Home/Progress shared counters from one [PractiseStatsSnapshot].
  void applyPracticeSnapshot({
    required PractiseStatsSnapshot snapshot,
    int? wordsSaved,
  }) {
    lastSnapshot = snapshot;
    hasPracticeCache = true;
    conversationsCompleted = snapshot.completedSessions;
    minutesDone = snapshot.minutesToday;
    streakDays = snapshot.streakDays;
    averageScorePercent =
        snapshot.hasAverageScore ? snapshot.averageScorePercent : 0;
    if (wordsSaved != null) {
      this.wordsSaved = wordsSaved;
      hasWordsCache = true;
    }
    cachedAt = DateTime.now();
    notifyListeners();
  }

  void applyWordsSaved(int count) {
    wordsSaved = count;
    hasWordsCache = true;
    cachedAt = DateTime.now();
    notifyListeners();
  }

  void applyProfileMeta({
    String? levelLabel,
    String? levelCode,
    DateTime? learningSince,
  }) {
    if (levelLabel != null) this.levelLabel = levelLabel;
    if (levelCode != null) this.levelCode = levelCode;
    if (learningSince != null) this.learningSince = learningSince;
    hasProfileCache = levelLabel != null ||
        levelCode != null ||
        learningSince != null ||
        hasProfileCache;
    cachedAt = DateTime.now();
    notifyListeners();
  }

  void recordWordSaved() {
    wordsSaved += 1;
    hasWordsCache = true;
    notifyListeners();
  }

  void recordWordRemoved() {
    if (wordsSaved <= 0) return;
    wordsSaved -= 1;
    hasWordsCache = true;
    notifyListeners();
  }

  void recordConversationCompleted({
    required int overallScore,
    int addedMinutes = 5,
  }) {
    conversationsCompleted += 1;
    minutesDone += addedMinutes;
    if (averageScorePercent <= 0) {
      averageScorePercent = overallScore.clamp(0, 100);
    } else {
      averageScorePercent =
          ((averageScorePercent + overallScore.clamp(0, 100)) / 2).round();
    }
    hasPracticeCache = true;
    notifyListeners();
  }
}
