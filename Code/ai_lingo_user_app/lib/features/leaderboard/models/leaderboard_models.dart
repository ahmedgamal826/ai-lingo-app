enum LeaderboardPeriod { weekly, overall }

enum LeaderboardStatus { loading, ready, empty, error }

class LeaderboardEntry {
  const LeaderboardEntry({
    required this.uid,
    required this.rank,
    required this.initials,
    required this.name,
    required this.quizCount,
    required this.points,
    this.isCurrentUser = false,
  });

  final String uid;
  final int rank;
  final String initials;
  final String name;
  final int quizCount;
  final int points;
  final bool isCurrentUser;

  String get pointsLabel {
    final raw = points.toString();
    final buffer = StringBuffer();
    for (var i = 0; i < raw.length; i++) {
      final remaining = raw.length - i;
      if (i > 0 && remaining % 3 == 0) buffer.write(',');
      buffer.write(raw[i]);
    }
    return buffer.toString();
  }

  String get podiumPointsLabel => '$pointsLabel pts';

  String get quizBadgeLabel =>
      quizCount == 1 ? '1 quiz' : '$quizCount quiz';

  LeaderboardEntry copyWith({
    String? uid,
    int? rank,
    String? initials,
    String? name,
    int? quizCount,
    int? points,
    bool? isCurrentUser,
  }) {
    return LeaderboardEntry(
      uid: uid ?? this.uid,
      rank: rank ?? this.rank,
      initials: initials ?? this.initials,
      name: name ?? this.name,
      quizCount: quizCount ?? this.quizCount,
      points: points ?? this.points,
      isCurrentUser: isCurrentUser ?? this.isCurrentUser,
    );
  }
}

class LeaderboardSnapshot {
  const LeaderboardSnapshot({
    required this.entries,
    required this.weekLabel,
    this.sourceDocumentCount = 0,
  });

  final List<LeaderboardEntry> entries;
  final String weekLabel;

  /// How many `leaderboard/{userId}` docs were readable (before period filter).
  final int sourceDocumentCount;

  bool get sourceCollectionEmpty => sourceDocumentCount <= 0;
}
