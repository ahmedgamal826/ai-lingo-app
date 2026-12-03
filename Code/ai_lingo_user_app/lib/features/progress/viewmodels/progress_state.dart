/// View state for the Progress screen.
class ProgressState {
  const ProgressState({
    this.isLoading = true,
    this.isRefreshing = false,
    this.hasLoadedPractice = false,
    this.hasLoadedProfile = false,
    this.errorMessage,
    this.streakDays = 0,
    this.weeklyMinutesByDay = const [0, 0, 0, 0, 0, 0, 0],
    this.weeklyMinutesTotal = 0,
    this.weeklyPercentChange,
    this.weekStart,
    this.conversationsCompleted = 0,
    this.wordsSaved = 0,
    this.hasWordsLoaded = false,
    this.averageOverallScore,
    this.averageGrammarScore,
    this.averageVocabularyScore,
    this.averageConversationScore,
    this.levelLabel,
    this.levelCode,
    this.learningSince,
  });

  /// True only while the first practice load is in flight (no cache yet).
  final bool isLoading;

  /// True while a background refresh runs with prior data still visible.
  final bool isRefreshing;

  final bool hasLoadedPractice;
  final bool hasLoadedProfile;
  final String? errorMessage;
  final int streakDays;
  final List<int> weeklyMinutesByDay;
  final int weeklyMinutesTotal;
  final int? weeklyPercentChange;
  final DateTime? weekStart;
  final int conversationsCompleted;
  final int wordsSaved;
  final bool hasWordsLoaded;
  final int? averageOverallScore;
  final int? averageGrammarScore;
  final int? averageVocabularyScore;
  final int? averageConversationScore;
  final String? levelLabel;
  final String? levelCode;
  final DateTime? learningSince;

  /// Show `--` / loading copy only when practice has never loaded.
  bool get showPracticePlaceholders => isLoading && !hasLoadedPractice;

  bool get showProfilePlaceholders =>
      isLoading && !hasLoadedProfile && !hasLoadedPractice;

  bool get hasStreak => streakDays > 0;
  bool get hasWeeklyActivity => weeklyMinutesTotal > 0;
  bool get hasAverageOverall => averageOverallScore != null;
  bool get hasLevel =>
      (levelCode != null && levelCode!.trim().isNotEmpty) ||
      (levelLabel != null && levelLabel!.trim().isNotEmpty);

  String get streakHeadline {
    if (showPracticePlaceholders) return 'Loading streak…';
    if (streakDays <= 0) return 'Start a practice streak.';
    if (streakDays == 1) return '1 day. Keep going.';
    return '$streakDays days. One great habit.';
  }

  String get streakBody {
    if (showPracticePlaceholders) {
      return 'Fetching your practice activity.';
    }
    if (streakDays <= 0) {
      return 'Practice today to begin your streak. Consistency builds fluency.';
    }
    if (streakDays >= 7) {
      return 'You practiced every day this week. Keep your momentum going!';
    }
    return 'You have practiced $streakDays day${streakDays == 1 ? '' : 's'} in a row. Keep going!';
  }

  String get weekRangeLabel {
    final start = weekStart;
    if (start == null) return '--';
    final end = start.add(const Duration(days: 6));
    const months = <String>[
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    if (start.month == end.month) {
      return '${months[start.month - 1]} ${start.day}–${end.day}';
    }
    return '${months[start.month - 1]} ${start.day}–'
        '${months[end.month - 1]} ${end.day}';
  }

  String get levelCaption {
    if (showProfilePlaceholders && !hasLevel && learningSince == null) {
      return 'Loading learning profile…';
    }
    final code = levelCode?.trim();
    final label = levelLabel?.trim();
    String levelPart;
    if (code != null &&
        code.isNotEmpty &&
        label != null &&
        label.isNotEmpty) {
      final alreadyPrefixed =
          label.toUpperCase().startsWith(code.toUpperCase());
      levelPart = alreadyPrefixed ? label : '$code $label';
    } else if (label != null && label.isNotEmpty) {
      levelPart = label;
    } else if (code != null && code.isNotEmpty) {
      levelPart = code;
    } else {
      levelPart = 'Level not set';
    }

    final since = learningSince;
    if (since == null) return levelPart;
    const months = <String>[
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final sinceLabel =
        '${months[since.month - 1]} ${since.day}, ${since.year}';
    return '$levelPart · Learning since $sinceLabel';
  }

  ProgressState copyWith({
    bool? isLoading,
    bool? isRefreshing,
    bool? hasLoadedPractice,
    bool? hasLoadedProfile,
    String? errorMessage,
    bool clearError = false,
    int? streakDays,
    List<int>? weeklyMinutesByDay,
    int? weeklyMinutesTotal,
    int? weeklyPercentChange,
    bool clearWeeklyPercentChange = false,
    DateTime? weekStart,
    int? conversationsCompleted,
    int? wordsSaved,
    bool? hasWordsLoaded,
    int? averageOverallScore,
    bool clearAverageOverallScore = false,
    int? averageGrammarScore,
    bool clearAverageGrammarScore = false,
    int? averageVocabularyScore,
    bool clearAverageVocabularyScore = false,
    int? averageConversationScore,
    bool clearAverageConversationScore = false,
    String? levelLabel,
    String? levelCode,
    DateTime? learningSince,
    bool clearLearningSince = false,
  }) {
    return ProgressState(
      isLoading: isLoading ?? this.isLoading,
      isRefreshing: isRefreshing ?? this.isRefreshing,
      hasLoadedPractice: hasLoadedPractice ?? this.hasLoadedPractice,
      hasLoadedProfile: hasLoadedProfile ?? this.hasLoadedProfile,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      streakDays: streakDays ?? this.streakDays,
      weeklyMinutesByDay: weeklyMinutesByDay ?? this.weeklyMinutesByDay,
      weeklyMinutesTotal: weeklyMinutesTotal ?? this.weeklyMinutesTotal,
      weeklyPercentChange: clearWeeklyPercentChange
          ? null
          : (weeklyPercentChange ?? this.weeklyPercentChange),
      weekStart: weekStart ?? this.weekStart,
      conversationsCompleted:
          conversationsCompleted ?? this.conversationsCompleted,
      wordsSaved: wordsSaved ?? this.wordsSaved,
      hasWordsLoaded: hasWordsLoaded ?? this.hasWordsLoaded,
      averageOverallScore: clearAverageOverallScore
          ? null
          : (averageOverallScore ?? this.averageOverallScore),
      averageGrammarScore: clearAverageGrammarScore
          ? null
          : (averageGrammarScore ?? this.averageGrammarScore),
      averageVocabularyScore: clearAverageVocabularyScore
          ? null
          : (averageVocabularyScore ?? this.averageVocabularyScore),
      averageConversationScore: clearAverageConversationScore
          ? null
          : (averageConversationScore ?? this.averageConversationScore),
      levelLabel: levelLabel ?? this.levelLabel,
      levelCode: levelCode ?? this.levelCode,
      learningSince:
          clearLearningSince ? null : (learningSince ?? this.learningSince),
    );
  }
}
