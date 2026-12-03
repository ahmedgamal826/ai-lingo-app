import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../viewmodels/learner_profile_cubit.dart';
import '../viewmodels/learner_profile_state.dart';
import '../widgets/profile_components.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_font_sizes.dart';
import '../../notifications/services/user_notifications_service.dart';

class NotificationsView extends StatefulWidget {
  const NotificationsView({super.key});

  @override
  State<NotificationsView> createState() => _NotificationsViewState();
}

class _NotificationsViewState extends State<NotificationsView> {
  final UserNotificationsService _service = UserNotificationsService();
  bool _unreadOnly = false;

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<LearnerProfileCubit, LearnerProfileState>(
        builder: (context, s) => ProfilePage(
          title: 'Notifications',
          child: ProfileBody(
            child: StreamBuilder<List<UserNotification>>(
              stream: _service.watchNotifications(),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return const Padding(
                    padding: EdgeInsets.all(20),
                    child: Text('Could not load notifications. Please try again.'),
                  );
                }
                if (!snapshot.hasData) {
                  return const Padding(
                    padding: EdgeInsets.all(24),
                    child: Center(child: CircularProgressIndicator()),
                  );
                }
                final all = snapshot.data!;
                final unread = all.where((item) => !item.isRead).length;
                final visible = _unreadOnly
                    ? all.where((item) => !item.isRead).toList()
                    : all;
                return Column(
                  children: [
                    Row(
                      children: [
                        Expanded(child: _filter('All', !_unreadOnly, () => setState(() => _unreadOnly = false))),
                        const SizedBox(width: AppDimensions.spaceSm),
                        Expanded(child: _filter('Unread • $unread', _unreadOnly, () => setState(() => _unreadOnly = true))),
                      ],
                    ),
                    const SizedBox(height: 18),
                    if (all.isNotEmpty)
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: unread == 0 ? null : _service.markAllRead,
                          child: const Text(
                            'Mark all as read',
                            style: TextStyle(fontSize: AppFontSizes.font11, color: AppColors.primary),
                          ),
                        ),
                      ),
                    if (visible.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 28),
                        child: Text('No notifications yet.'),
                      )
                    else
                      for (final item in visible)
                        _notification(
                          _iconFor(item.type),
                          item.title,
                          item.body,
                          _timeLabel(item.createdAt),
                          unread: !item.isRead,
                          onTap: () {
                            if (!item.isRead) _service.markRead(item.id);
                          },
                        ),
                  ],
                );
              },
            ),
          ),
        ),
      );

  String _iconFor(String type) {
    switch (type) {
      case 'practice': return 'book-open';
      case 'vocabulary': return 'book-open';
      case 'complaint': return 'messages-square';
      case 'complaint_status': return 'messages-square';
      case 'complaint_reply': return 'messages-square';
      case 'quiz': return 'trophy';
      default: return 'bell';
    }
  }

  String _timeLabel(DateTime? date) {
    if (date == null) return 'Just now';
    final difference = DateTime.now().difference(date);
    if (difference.inMinutes < 1) return 'Just now';
    if (difference.inHours < 1) return '${difference.inMinutes} min ago';
    if (difference.inDays < 1) return '${difference.inHours} hours ago';
    if (difference.inDays == 1) return 'Yesterday';
    return '${date.day}/${date.month}/${date.year}';
  }

  static Widget _filter(String text, bool selected, VoidCallback onTap) =>
      GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: selected ? AppColors.primaryLight : AppColors.indicatorInactive,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            text,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: AppFontSizes.font10,
              color: selected ? AppColors.primary : AppColors.textSecondary,
            ),
          ),
        ),
      );

  static Widget _notification(
    String icon,
    String title,
    String body,
    String time, {
    required bool unread,
    required VoidCallback onTap,
  }) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(11),
    child: Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: unread ? AppColors.primaryLight.withValues(alpha: .65) : AppColors.white,
        borderRadius: BorderRadius.circular(11),
        border: unread ? null : Border.all(color: AppColors.indicatorInactive),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(color: AppColors.white, borderRadius: BorderRadius.circular(9)),
            child: SvgAssetIcon(icon, size: 14, color: AppColors.primary),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontSize: AppFontSizes.font11, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
                const SizedBox(height: 5),
                Text(body, style: const TextStyle(fontSize: AppFontSizes.font10, height: 1.45, color: AppColors.textSecondary)),
                const SizedBox(height: 6),
                Text('$time • ${unread ? 'Unread' : 'Read'}', style: const TextStyle(fontSize: AppFontSizes.font9, color: AppColors.textSecondary)),
              ],
            ),
          ),
          if (unread)
            const Padding(
              padding: EdgeInsets.only(left: 6, top: 4),
              child: Icon(Icons.circle, size: 7, color: AppColors.primary),
            ),
        ],
      ),
    ),
  );
}
