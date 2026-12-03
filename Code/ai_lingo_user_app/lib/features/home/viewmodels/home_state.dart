import 'package:ai_lingo_user_app/core/constants/app_assets.dart';
import 'package:ai_lingo_user_app/core/constants/app_strings.dart';

import '../models/home_models.dart';

/// View state for the Home screen.
class HomeState {
  const HomeState({
    required this.userInitials,
    required this.userName,
    required this.levelLabel,
    required this.rank,
    required this.unreadCount,
    required this.streakLabel,
    required this.minutesDone,
    required this.minutesGoal,
    required this.progressPercent,
    required this.scenarios,
    required this.savedWord,
    required this.stats,
    this.selectedNavIndex = 0,
    this.isLoadingStats = false,
    this.isRefreshingStats = false,
    this.hasLoadedStats = false,
    this.isSpeakingWord = false,
    this.statsError,
  });

  factory HomeState.initial() {
    return HomeState(
      userInitials: 'AC',
      userName: 'Alex',
      levelLabel: 'B1 Intermediate · Keep it going!',
      rank: 0,
      unreadCount: 0,
      streakLabel: '🔥 0-day streak',
      minutesDone: 0,
      minutesGoal: 15,
      progressPercent: 0,
      selectedNavIndex: 0,
      isLoadingStats: true,
      scenarios: const [
        ScenarioSuggestion(
          title: 'At a restaurant',
          meta: 'Everyday · 8 min',
          iconAsset: AppAssets.utensils,
        ),
        ScenarioSuggestion(
          title: 'Job interview',
          meta: 'Career · 12 min',
          iconAsset: AppAssets.briefcaseBusiness,
        ),
      ],
      savedWord: SavedWordPreview.empty(),
      stats: const [
        LearningStat(value: '--', label: AppStrings.conversationsLabel),
        LearningStat(value: '--', label: AppStrings.wordsSavedLabel),
        LearningStat(value: '--', label: AppStrings.avgScoreLabel),
      ],
    );
  }

  final String userInitials;
  final String userName;
  final String levelLabel;
  final int rank;
  final int unreadCount;
  final String streakLabel;
  final int minutesDone;
  final int minutesGoal;
  final int progressPercent;
  final List<ScenarioSuggestion> scenarios;
  final SavedWordPreview savedWord;
  final List<LearningStat> stats;
  final int selectedNavIndex;
  final bool isLoadingStats;
  final bool isRefreshingStats;
  final bool hasLoadedStats;
  final bool isSpeakingWord;
  final String? statsError;

  String get greeting => 'Hey, $userName 👋';

  String get progressLabel =>
      '$minutesDone of $minutesGoal ${AppStrings.minutesTodaySuffix}';

  String get progressPercentLabel => '$progressPercent%';

  /// Slider fraction derived from the same percent used in the label.
  double get progressFraction => (progressPercent / 100).clamp(0.0, 1.0);

  String get rankLabel => '#$rank';

  HomeState copyWith({
    String? userInitials,
    String? userName,
    String? levelLabel,
    int? rank,
    int? unreadCount,
    String? streakLabel,
    int? minutesDone,
    int? minutesGoal,
    int? progressPercent,
    List<ScenarioSuggestion>? scenarios,
    SavedWordPreview? savedWord,
    List<LearningStat>? stats,
    int? selectedNavIndex,
    bool? isLoadingStats,
    bool? isRefreshingStats,
    bool? hasLoadedStats,
    bool? isSpeakingWord,
    String? statsError,
    bool clearStatsError = false,
  }) {
    return HomeState(
      userInitials: userInitials ?? this.userInitials,
      userName: userName ?? this.userName,
      levelLabel: levelLabel ?? this.levelLabel,
      rank: rank ?? this.rank,
      unreadCount: unreadCount ?? this.unreadCount,
      streakLabel: streakLabel ?? this.streakLabel,
      minutesDone: minutesDone ?? this.minutesDone,
      minutesGoal: minutesGoal ?? this.minutesGoal,
      progressPercent: progressPercent ?? this.progressPercent,
      scenarios: scenarios ?? this.scenarios,
      savedWord: savedWord ?? this.savedWord,
      stats: stats ?? this.stats,
      selectedNavIndex: selectedNavIndex ?? this.selectedNavIndex,
      isLoadingStats: isLoadingStats ?? this.isLoadingStats,
      isRefreshingStats: isRefreshingStats ?? this.isRefreshingStats,
      hasLoadedStats: hasLoadedStats ?? this.hasLoadedStats,
      isSpeakingWord: isSpeakingWord ?? this.isSpeakingWord,
      statsError: clearStatsError ? null : (statsError ?? this.statsError),
    );
  }
}
