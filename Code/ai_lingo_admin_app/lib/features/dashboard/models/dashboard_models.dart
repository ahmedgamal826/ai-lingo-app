/// One statistic card (e.g. Total Users).
class DashboardStat {
  const DashboardStat({
    required this.title,
    required this.value,
    required this.iconName,
    this.caption,
  });

  final String title;
  final String value;

  /// SVG name from `assets/icons/` (e.g. 'users-round').
  final String iconName;
  final String? caption;
}

/// One row in "Recent activities".
class DashboardActivity {
  const DashboardActivity({
    required this.title,
    required this.subtitle,
    required this.iconName,
    this.type = '',
    this.targetId = '',
    this.createdAt = 0,
  });

  /// Type of the activity, used to decide which screen it opens.
  static const String typeComplaint = 'complaint';
  static const String typeQuiz = 'quiz';

  final String title;

  /// Details shown under the title. The "time ago" part is added by the view.
  final String subtitle;

  /// SVG name from `assets/icons/` (e.g. 'clipboard-check').
  final String iconName;

  /// [typeComplaint], [typeQuiz] or empty.
  final String type;

  /// e.g. a quiz id ("quiz-46"). Empty when not needed.
  final String targetId;

  /// Milliseconds since epoch. 0 = unknown.
  final int createdAt;

  DashboardActivity withSubtitle(String value) {
    return DashboardActivity(
      title: title,
      subtitle: value,
      iconName: iconName,
      type: type,
      targetId: targetId,
      createdAt: createdAt,
    );
  }

  Map<String, dynamic> toJson() => {
    'title': title,
    'subtitle': subtitle,
    'iconName': iconName,
    'type': type,
    'targetId': targetId,
    'createdAt': createdAt,
  };

  factory DashboardActivity.fromJson(Map<String, dynamic> json) {
    return DashboardActivity(
      title: json['title'] as String? ?? '',
      subtitle: json['subtitle'] as String? ?? '',
      iconName: json['iconName'] as String? ?? 'clipboard-check',
      type: json['type'] as String? ?? '',
      targetId: json['targetId'] as String? ?? '',
      createdAt: (json['createdAt'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Everything the dashboard stores locally.
/// "Total Quizzes" is not here: it is read live from the QuizzesCubit.
class DashboardData {
  const DashboardData({
    required this.adminName,
    required this.totalUsers,
    required this.activeUsers,
    required this.newUsersThisWeek,
    required this.pendingComplaints,
    required this.activities,
  });

  final String adminName;
  final int totalUsers;
  final int activeUsers;
  final int newUsersThisWeek;
  final int pendingComplaints;
  final List<DashboardActivity> activities;

  /// Values used the first time the app runs.
  factory DashboardData.initial() {
    final now = DateTime.now().millisecondsSinceEpoch;
    return DashboardData(
      adminName: 'Jamie Morgan',
      totalUsers: 1248,
      activeUsers: 846,
      newUsersThisWeek: 48,
      pendingComplaints: 8,
      activities: [
        DashboardActivity(
          title: 'Alex Carter submitted a complaint',
          subtitle: '#C-1042 · Quiz & scoring',
          iconName: 'message-square-warning',
          type: DashboardActivity.typeComplaint,
          createdAt: now - const Duration(hours: 13).inMilliseconds,
        ),
        DashboardActivity(
          title: 'Week 46 test closed',
          subtitle: '182 submissions',
          iconName: 'clipboard-check',
          type: DashboardActivity.typeQuiz,
          targetId: 'quiz-46',
          createdAt: now - const Duration(days: 13).inMilliseconds,
        ),
      ],
    );
  }

  String get firstName {
    final parts = adminName.trim().split(' ');
    return parts.isEmpty || parts.first.isEmpty ? 'Admin' : parts.first;
  }

  String get initials {
    final parts = adminName
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'A';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return (parts.first[0] + parts.last[0]).toUpperCase();
  }

  /// e.g. 67.8
  double get engagementPercent =>
      totalUsers == 0 ? 0 : activeUsers * 100 / totalUsers;

  DashboardData copyWith({
    String? adminName,
    int? totalUsers,
    int? activeUsers,
    int? newUsersThisWeek,
    int? pendingComplaints,
    List<DashboardActivity>? activities,
  }) {
    return DashboardData(
      adminName: adminName ?? this.adminName,
      totalUsers: totalUsers ?? this.totalUsers,
      activeUsers: activeUsers ?? this.activeUsers,
      newUsersThisWeek: newUsersThisWeek ?? this.newUsersThisWeek,
      pendingComplaints: pendingComplaints ?? this.pendingComplaints,
      activities: activities ?? this.activities,
    );
  }

  Map<String, dynamic> toJson() => {
    'adminName': adminName,
    'totalUsers': totalUsers,
    'activeUsers': activeUsers,
    'newUsersThisWeek': newUsersThisWeek,
    'pendingComplaints': pendingComplaints,
    'activities': [for (final a in activities) a.toJson()],
  };

  factory DashboardData.fromJson(Map<String, dynamic> json) {
    final fallback = DashboardData.initial();
    final rawActivities = json['activities'];
    return DashboardData(
      adminName: json['adminName'] as String? ?? fallback.adminName,
      totalUsers: (json['totalUsers'] as num?)?.toInt() ?? fallback.totalUsers,
      activeUsers:
      (json['activeUsers'] as num?)?.toInt() ?? fallback.activeUsers,
      newUsersThisWeek:
      (json['newUsersThisWeek'] as num?)?.toInt() ??
          fallback.newUsersThisWeek,
      pendingComplaints:
      (json['pendingComplaints'] as num?)?.toInt() ??
          fallback.pendingComplaints,
      activities: rawActivities is List
          ? [
        for (final item in rawActivities)
          if (item is Map<String, dynamic>)
            DashboardActivity.fromJson(item),
      ]
          : fallback.activities,
    );
  }
}