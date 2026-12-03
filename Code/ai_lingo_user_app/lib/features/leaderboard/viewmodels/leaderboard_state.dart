import '../models/leaderboard_models.dart';

class LeaderboardState {
  const LeaderboardState({
    required this.period,
    required this.selectedNavIndex,
    required this.status,
    required this.weeklyTop,
    required this.weeklyRanking,
    required this.overallTop,
    required this.overallRanking,
    required this.weeklyCaption,
    required this.overallCaption,
    this.sourceCollectionEmpty = false,
    this.errorMessage,
  });

  factory LeaderboardState.initial() {
    return const LeaderboardState(
      period: LeaderboardPeriod.weekly,
      selectedNavIndex: 0,
      status: LeaderboardStatus.loading,
      weeklyTop: [],
      weeklyRanking: [],
      overallTop: [],
      overallRanking: [],
      weeklyCaption: "THIS WEEK'S STARS",
      overallCaption: 'ALL-TIME ACHIEVERS',
      sourceCollectionEmpty: false,
    );
  }

  final LeaderboardPeriod period;
  final int selectedNavIndex;
  final LeaderboardStatus status;
  final List<LeaderboardEntry> weeklyTop;
  final List<LeaderboardEntry> weeklyRanking;
  final List<LeaderboardEntry> overallTop;
  final List<LeaderboardEntry> overallRanking;
  final String weeklyCaption;
  final String overallCaption;

  /// True when `leaderboard` has no readable learner documents yet.
  final bool sourceCollectionEmpty;
  final String? errorMessage;

  bool get isWeekly => period == LeaderboardPeriod.weekly;

  String get podiumCaption => isWeekly ? weeklyCaption : overallCaption;

  List<LeaderboardEntry> get topLearners => isWeekly ? weeklyTop : overallTop;

  List<LeaderboardEntry> get ranking =>
      isWeekly ? weeklyRanking : overallRanking;

  LeaderboardState copyWith({
    LeaderboardPeriod? period,
    int? selectedNavIndex,
    LeaderboardStatus? status,
    List<LeaderboardEntry>? weeklyTop,
    List<LeaderboardEntry>? weeklyRanking,
    List<LeaderboardEntry>? overallTop,
    List<LeaderboardEntry>? overallRanking,
    String? weeklyCaption,
    String? overallCaption,
    bool? sourceCollectionEmpty,
    String? errorMessage,
    bool clearError = false,
  }) {
    return LeaderboardState(
      period: period ?? this.period,
      selectedNavIndex: selectedNavIndex ?? this.selectedNavIndex,
      status: status ?? this.status,
      weeklyTop: weeklyTop ?? this.weeklyTop,
      weeklyRanking: weeklyRanking ?? this.weeklyRanking,
      overallTop: overallTop ?? this.overallTop,
      overallRanking: overallRanking ?? this.overallRanking,
      weeklyCaption: weeklyCaption ?? this.weeklyCaption,
      overallCaption: overallCaption ?? this.overallCaption,
      sourceCollectionEmpty:
          sourceCollectionEmpty ?? this.sourceCollectionEmpty,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}
