import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../../core/theme/app_colors.dart';
import '../widgets/notification_card.dart';
import '../widgets/notification_data.dart';
import '../services/firestore_admin_notifications_service.dart';
import '../widgets/notification_section_header.dart';
import '../widgets/notifications_filter.dart';
import '../widgets/notifications_header.dart';
import '../widgets_core/custom_bottom_nav_bar.dart';

class NotificationsView extends StatefulWidget {
  const NotificationsView({super.key, this.showBottomNavigationBar = true});

  final bool showBottomNavigationBar;

  @override
  State<NotificationsView> createState() => _NotificationsViewState();
}

class _NotificationsViewState extends State<NotificationsView> {
  int _selectedFilter = 0;
  int _selectedNav = 3;
  final FirestoreAdminNotificationsService _service =
      FirestoreAdminNotificationsService();
  late final Stream<List<NotificationData>> _notificationsStream =
      _service.watchNotifications();
  List<NotificationData> _notifications = const [];

  int get _unreadCount => _notifications.where((n) => n.unread).length;

  Future<void> _markAllRead() async {
    try {
      await _service.markAllAsRead();
    } catch (_) {
      // Keep the notification screen usable if Firestore is temporarily unavailable.
    }
  }

  Future<void> _markAsRead(NotificationData item) async {
    if (!item.unread || item.id.isEmpty) return;
    try {
      await _service.markAsRead(item.id);
    } catch (_) {
      // The live stream remains the source of truth for read state.
    }
  }

  Future<void> _confirmDelete(NotificationData item) async {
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
    return Scaffold(
      backgroundColor: const Color(0xFFF7F8FC),
      body: SafeArea(
        child: Column(
          children: [
            NotificationsHeader(onMarkAllRead: _markAllRead),
            Expanded(
              child: StreamBuilder<List<NotificationData>>(
                stream: _notificationsStream,
                builder: (context, snapshot) {
                  if (snapshot.hasData) _notifications = snapshot.data!;
                  final visible = _selectedFilter == 1
                      ? _notifications.where((n) => n.unread).toList()
                      : _notifications;
                  return ListView(
                    padding: EdgeInsets.fromLTRB(16.w, 16.h, 16.w, 20.h),
                    children: [
                      NotificationsFilter(
                        selectedFilter: _selectedFilter,
                        unreadCount: _unreadCount,
                        onFilterChanged: (index) =>
                            setState(() => _selectedFilter = index),
                      ),
                      SizedBox(height: 14.h),
                      NotificationSectionHeader(onMarkAllRead: _markAllRead),
                      SizedBox(height: 12.h),
                      if (snapshot.hasError)
                        Padding(
                          padding: EdgeInsets.symmetric(vertical: 20.h),
                          child: Text('Could not load notifications: ${snapshot.error}'),
                        )
                      else if (snapshot.connectionState == ConnectionState.waiting &&
                          _notifications.isEmpty)
                        const Center(child: CircularProgressIndicator())
                      else if (visible.isEmpty)
                        const Center(child: Text('No notifications yet.'))
                      else
                        for (final item in visible) ...[
                          NotificationCard(
                            data: item,
                            onTap: () => _markAsRead(item),
                            onLongPress: () => _confirmDelete(item),
                          ),
                          SizedBox(height: 12.h),
                        ],
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: widget.showBottomNavigationBar
      // bottomNavigationBar: showBottomNavigationBar
          ? CustomBottomNavBar(
        currentIndex: _selectedNav,
        onTap: (index) => setState(() => _selectedNav = index),
        items: const [
          BottomNavItem(label: 'Dashboard', icon: Icons.dashboard_outlined, iconAsset: 'assets/icons/layout-dashboard.svg'),
          BottomNavItem(label: 'Quizzes', icon: Icons.assignment_outlined, iconAsset: 'assets/icons/clipboard-list.svg'),
          BottomNavItem(label: 'Complaints', icon: Icons.forum_outlined, iconAsset: 'assets/icons/messages-square.svg'),
          BottomNavItem(label: 'Notifications', icon: Icons.notifications_none, iconAsset: 'assets/icons/bell.svg'),
          BottomNavItem(label: 'Profile', icon: Icons.person_outline, iconAsset: 'assets/icons/user-round.svg'),
        ],
      )
          : null,
    );
  }
}
