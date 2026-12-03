import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../notifications/services/user_notifications_service.dart';
import '../viewmodels/learner_profile_cubit.dart';
import '../viewmodels/learner_profile_state.dart';
import '../widgets/profile_components.dart';

class NotificationsView extends StatefulWidget {
  const NotificationsView({super.key});

  @override
  State<NotificationsView> createState() => _NotificationsViewState();
}

class _NotificationsViewState extends State<NotificationsView> {
  final UserNotificationsService _service = UserNotificationsService();
  bool _unreadOnly = false;

  Future<void> _confirmDelete(UserNotification item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete notification?'),
        content: const Text('Are you sure you want to delete this notification?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('OK'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      try {
        await _service.deleteNotification(item.id);
      } catch (_) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not delete notification. Please try again.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<LearnerProfileCubit, LearnerProfileState>(
      builder: (context, s) => ProfilePage(
        title: 'Notifications',
        child: ProfileBody(
          child: StreamBuilder<List<UserNotification>>(
            stream: _service.watchNotifications(),
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return Padding(
                  padding: const EdgeInsets.all(20),
                  child: Text(
                    'Could not load notifications. Please try again.',
                    style: AppTextStyles.bodySecondary,
                  ),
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
              final visible =
                  _unreadOnly ? all.where((item) => !item.isRead).toList() : all;

              return Column(
                children: [
                  ProfileSegmentedTabs(
                    labels: ['All', 'Unread • $unread'],
                    selectedIndex: _unreadOnly ? 1 : 0,
                    onChanged: (index) =>
                        setState(() => _unreadOnly = index == 1),
                  ),
                  const SizedBox(height: AppDimensions.spaceMd),
                  if (all.isNotEmpty)
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: unread == 0 ? null : _service.markAllRead,
                        child: Text(
                          'Mark all as read',
                          style: AppTextStyles.link.copyWith(fontSize: 12),
                        ),
                      ),
                    ),
                  if (visible.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 32),
                      child: Text(
                        'No notifications yet.',
                        style: AppTextStyles.bodySecondary,
                      ),
                    )
                  else
                    for (final item in visible)
                      _NotificationCard(
                        icon: _iconFor(item.type),
                        title: item.title,
                        body: item.body,
                        time: _timeLabel(item.createdAt),
                        unread: !item.isRead,
                        onTap: () {
                          if (!item.isRead) _service.markRead(item.id);
                        },
                        onLongPress: () => _confirmDelete(item),
                      ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  String _iconFor(String type) {
    switch (type) {
      case 'practice':
      case 'vocabulary':
        return 'book-open';
      case 'complaint':
      case 'complaint_status':
      case 'complaint_reply':
        return 'messages-square';
      case 'quiz':
        return 'trophy';
      default:
        return 'bell';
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
}

class _NotificationCard extends StatelessWidget {
  const _NotificationCard({
    required this.icon,
    required this.title,
    required this.body,
    required this.time,
    required this.unread,
    required this.onTap,
    required this.onLongPress,
  });

  final String icon;
  final String title;
  final String body;
  final String time;
  final bool unread;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          onLongPress: onLongPress,
          borderRadius: BorderRadius.circular(AppDimensions.radiusLg),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: unread
                  ? AppColors.primaryLight.withValues(alpha: 0.7)
                  : AppColors.white,
              borderRadius: BorderRadius.circular(AppDimensions.radiusLg),
              border: Border.all(
                color: unread
                    ? AppColors.primarySoft
                    : AppColors.indicatorInactive,
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 36,
                  height: 36,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: AppColors.white,
                    borderRadius:
                        BorderRadius.circular(AppDimensions.radiusMd),
                  ),
                  child: SvgAssetIcon(
                    icon,
                    size: 16,
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: AppTextStyles.cardTitle.copyWith(fontSize: 13),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        body,
                        style: AppTextStyles.bodySecondary.copyWith(
                          height: 1.45,
                        ),
                        maxLines: 4,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '$time • ${unread ? 'Unread' : 'Read'}',
                        style: AppTextStyles.meta,
                      ),
                    ],
                  ),
                ),
                if (unread)
                  const Padding(
                    padding: EdgeInsets.only(left: 6, top: 4),
                    child: Icon(
                      Icons.circle,
                      size: 8,
                      color: AppColors.primary,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
