import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'profile_welcome_row.dart';
import '../../../core/theme/app_colors.dart';
import '../../complaints/views/complaints_view.dart';
import '../../notifications/views/broadcast_announcement_view.dart';
import '../../notifications/views/notifications_view.dart';
import '../../notifications/services/firestore_admin_notifications_service.dart';
import '../../notifications/widgets/notification_data.dart';
import '../../quizzes/models/quiz_models.dart';
import '../../quizzes/viewmodels/quizzes_cubit.dart';
import '../../quizzes/viewmodels/quizzes_state.dart';
import '../../quizzes/views/quiz_form_view.dart';
// import '../../quizzes/models/quiz_models.dart';
// import '../../quizzes/views/quiz_form_view.dart';
// import '../../notifications/views/notifications_view.dart';
import '../../quizzes/views/quiz_overview_view.dart';
import '../models/dashboard_models.dart';
import '../services/firestore_dashboard_service.dart';
import '../viewmodels/dashboard_cubit.dart';
import '../viewmodels/dashboard_state.dart';
import '../widgets/dashboard_header.dart';
import '../widgets/dashboard_section_title.dart';
import '../widgets/dashboard_stat_card.dart';
import '../widgets/quick_action_tile.dart';
import '../widgets/recent_activity_card.dart';
import '../widgets/welcome_row.dart';
import '../../profile/services/admin_profile_service.dart';

/// Admin dashboard. Works on its own (opened after login) and inside the
/// app shell. Its data comes from [DashboardCubit] (SharedPreferences), and
/// "Total Quizzes" from [QuizzesCubit]. The optional callbacks let the shell
/// override navigation (for example, to switch tabs).
///
/// TODO: when the API is ready, replace `LocalDashboardService()` below.
class DashboardView extends StatelessWidget {
  const DashboardView({
    super.key,
    this.onCreateQuiz,
    this.onBroadcast,
    this.onComplaints,
    this.onNotifications,
    this.onSeeAll,
  });

  final VoidCallback? onCreateQuiz;
  final VoidCallback? onBroadcast;
  final VoidCallback? onComplaints;
  final VoidCallback? onNotifications;
  final VoidCallback? onSeeAll;

  // TODO: move to AppColors once the team agrees on a background color.
  static const Color _background = Color(0xFFF8F9FC);

  static const List<String> _weekdays = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];

  static const List<String> _months = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];

  // ------------------------------------------------------------- helpers

  static String _greeting(DateTime now) {
    if (now.hour < 12) return 'Good morning';
    if (now.hour < 17) return 'Good afternoon';
    return 'Good evening';
  }

  static String _date(DateTime now) =>
      '${_weekdays[now.weekday - 1]}, ${_months[now.month - 1]} ${now.day}';

  /// 1248 -> "1,248"
  static String _number(int value) {
    final digits = value.toString();
    final buffer = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) buffer.write(',');
      buffer.write(digits[i]);
    }
    return buffer.toString();
  }

  static String _ago(int createdAt) {
    if (createdAt <= 0) return '';
    final diff = DateTime.now().difference(
      DateTime.fromMillisecondsSinceEpoch(createdAt),
    );
    if (diff.inMinutes < 1) return 'just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    return '${diff.inDays}d ago';
  }

  /// Adds the "time ago" part to the stored details.
  static DashboardActivity _display(DashboardActivity activity) {
    final ago = _ago(activity.createdAt);
    if (ago.isEmpty) return activity;
    final text = activity.subtitle.isEmpty
        ? ago
        : '${activity.subtitle} · $ago';
    return activity.withSubtitle(text);
  }

  // ---------------------------------------------------------- navigation

  /// Opens [page] and refreshes the dashboard when the admin comes back.
  Future<void> _push(BuildContext context, Widget page) async {
    final cubit = context.read<DashboardCubit>();
    await Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => page));
    if (!cubit.isClosed) cubit.load(silent: true);
  }

  void _openCreateQuiz(BuildContext context) {
    if (onCreateQuiz != null) {
      onCreateQuiz!();
      return;
    }
    _push(context, const QuizFormView.create());
  }

  void _openBroadcast(BuildContext context) {
    if (onBroadcast != null) {
      onBroadcast!();
      return;
    }
    _push(context, const BroadcastAnnouncementView());
  }

  void _openComplaints(BuildContext context) {
    if (onComplaints != null) {
      onComplaints!();
      return;
    }
    // ComplaintsView is a tab body (no Scaffold), so it gets a slim app bar
    // with a back button when opened on its own.
    _push(
      context,
      Scaffold(
        backgroundColor: _background,
        appBar: AppBar(
          toolbarHeight: 44.h,
          elevation: 0,
          scrolledUnderElevation: 0,
          backgroundColor: AppColors.white,
        ),
        body: const ComplaintsView(),
      ),
    );
  }

  void _openNotifications(BuildContext context) {
    if (onNotifications != null) {
      onNotifications!();
      return;
    }
    _push(context, const NotificationsView());
  }

  void _openQuiz(BuildContext context, String quizId) {
    Quiz? quiz;
    for (final q in context.read<QuizzesCubit>().state.quizzes) {
      if (q.id == quizId) {
        quiz = q;
        break;
      }
    }
    if (quiz == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('This quiz no longer exists.')),
      );
      return;
    }
    _push(context, QuizOverviewView(quiz: quiz));
  }

  void _openActivity(BuildContext context, DashboardActivity activity) {
    switch (activity.type) {
      case DashboardActivity.typeComplaint:
        _openComplaints(context);
      case DashboardActivity.typeQuiz:
        _openQuiz(context, activity.targetId);
    }
  }

  // --------------------------------------------------------------- build

  Widget _statsRow(DashboardStat a, DashboardStat b) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: DashboardStatCard(stat: a)),
        SizedBox(width: 12.w),
        Expanded(child: DashboardStatCard(stat: b)),
      ],
    );
  }

  Widget _content(BuildContext context, DashboardData data) {
    final now = DateTime.now();
    final quizzesState = context.watch<QuizzesCubit>().state;
    final totalQuizzes = quizzesState.status == QuizzesStatus.success
        ? '${quizzesState.quizzes.length}'
        : '–';

    final stats = [
      DashboardStat(
        title: 'Total Users',
        value: _number(data.totalUsers),
        iconName: 'users-round',
        caption: '↑ ${data.newUsersThisWeek} this week',
      ),
      DashboardStat(
        title: 'Active Users',
        value: _number(data.activeUsers),
        iconName: 'user-round-check',
        caption: '${data.engagementPercent.toStringAsFixed(1)}% engagement',
      ),
      DashboardStat(
        title: 'Total Quizzes',
        value: totalQuizzes,
        iconName: 'clipboard-list',
      ),
      DashboardStat(
        title: 'Pending Complaints',
        value: '${data.pendingComplaints}',
        iconName: 'messages-square',
      ),
    ];

    return ListView(
      padding: EdgeInsets.fromLTRB(20.w, 16.h, 20.w, 24.h),
      children: [
        ProfileWelcomeRow(greeting: _greeting(now), subtitle: _date(now)),
        SizedBox(height: 16.h),
        _statsRow(stats[0], stats[1]),
        SizedBox(height: 12.h),
        _statsRow(stats[2], stats[3]),
        SizedBox(height: 20.h),
        const DashboardSectionTitle(title: 'Quick actions'),
        SizedBox(height: 12.h),
        Row(
          children: [
            Expanded(
              child: QuickActionTile(
                iconName: 'plus',
                label: 'Create quiz',
                onTap: () => _openCreateQuiz(context),
              ),
            ),
            SizedBox(width: 8.w),
            Expanded(
              child: QuickActionTile(
                iconName: 'megaphone',
                label: 'Broadcast',
                onTap: () => _openBroadcast(context),
              ),
            ),
            SizedBox(width: 8.w),
            Expanded(
              child: QuickActionTile(
                iconName: 'inbox',
                label: 'Complaints',
                onTap: () => _openComplaints(context),
              ),
            ),
          ],
        ),
        SizedBox(height: 20.h),
        DashboardSectionTitle(
          title: 'Recent activities',
          actionLabel: 'See all',
          onActionTap: () => _openNotifications(context),
        ),
        SizedBox(height: 12.h),
        if (data.activities.isEmpty)
          Padding(
            padding: EdgeInsets.symmetric(vertical: 24.h),
            child: Center(
              child: Text(
                'No recent activity yet.',
                style: TextStyle(
                  fontSize: 12.sp,
                  color: AppColors.textSecondary,
                ),
              ),
            ),
          )
        else
          RecentActivityCard(
            activities: [for (final a in data.activities) _display(a)],
            onTap: (activity) => _openActivity(context, activity),
          ),
      ],
    );
  }

  Widget _body(BuildContext context, DashboardState state) {
    final data = state.data;
    if (data != null) return _content(context, data);

    if (state.status == DashboardStatus.failure) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              state.errorMessage ?? 'Something went wrong.',
              style: TextStyle(fontSize: 12.sp, color: AppColors.textSecondary),
            ),
            TextButton(
              onPressed: () => context.read<DashboardCubit>().load(),
              child: const Text('Retry'),
            ),
          ],
        ),
      );
    }
    return const Center(child: CircularProgressIndicator());
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider<DashboardCubit>(
      create: (_) => DashboardCubit(FirestoreDashboardService())..load(),
      // Scaffold gives the texts a Material ancestor (no yellow underlines)
      // when the dashboard is opened outside the shell.
      child: Builder(
        builder: (context) => Scaffold(
          backgroundColor: _background,
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // White app bar (matches Figma)
              ColoredBox(
                color: AppColors.white,
                child: SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(20.w, 16.h, 20.w, 12.h),
                    child: StreamBuilder<List<NotificationData>>(
                      stream: FirestoreAdminNotificationsService().watchNotifications(),
                      builder: (context, snapshot) {
                        final unreadCount = snapshot.hasData
                            ? snapshot.data!.where((item) => item.unread).length
                            : 0;
                        return DashboardHeader(
                          onBellTap: () => _openNotifications(context),
                          unreadCount: unreadCount,
                        );
                      },
                    ),
                  ),
                ),
              ),
              Expanded(
                child: BlocBuilder<DashboardCubit, DashboardState>(
                  builder: _body,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
