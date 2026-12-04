import 'package:cloud_firestore/cloud_firestore.dart';

class NotificationData {
  NotificationData({
    this.id = '',
    required this.title,
    required this.category,
    required this.description,
    required this.date,
    required this.icon,
    required this.unread,
    required this.type,
    this.sortAt,
  });

  final String id;
  final String title;
  final String category;
  final String description;
  final String date;
  final String icon;
  bool unread;
  String type;
  final DateTime? sortAt;

  factory NotificationData.fromFirestore(
    QueryDocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data();
    final timestamp = data['updatedAt'] is Timestamp
        ? data['updatedAt'] as Timestamp
        : data['createdAt'] as Timestamp?;
    final date = timestamp?.toDate() ?? DateTime.now();
    final unread = data['isRead'] != true;
    return NotificationData(
      id: doc.id,
      title: data['title'] as String? ?? _titleFor(data['type'] as String?),
      category: data['category'] as String? ?? _categoryFor(data['type'] as String?),
      description: data['description'] as String? ?? data['body'] as String? ?? '',
      date: _formatDate(date),
      icon: data['icon'] as String? ?? _iconFor(data['type'] as String?),
      unread: unread,
      type: data['isRead'] == true ? 'Read' : (unread ? 'Unread' : 'Read'),
      sortAt: timestamp?.toDate(),
    );
  }

  static String _formatDate(DateTime value) {
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    final hour = value.hour % 12 == 0 ? 12 : value.hour % 12;
    final minute = value.minute.toString().padLeft(2, '0');
    final period = value.hour >= 12 ? 'PM' : 'AM';
    return '${months[value.month - 1]} ${value.day} · $hour:$minute $period';
  }

  static String _titleFor(String? eventType) {
    switch (eventType) {
      case 'complaint':
        return 'New complaint received';
      case 'ai_chat':
        return 'Student started an AI conversation';
      case 'practice_open':
        return 'Student opened Practice';
      case 'weekly_quiz_open':
        return 'Student opened a weekly quiz';
      default:
        return 'New notification';
    }
  }

  static String _categoryFor(String? eventType) {
    switch (eventType) {
      case 'complaint':
        return 'New complaint';
      case 'ai_chat':
        return 'Practice · AI conversation';
      case 'practice_open':
        return 'Practice · Student activity';
      case 'weekly_quiz_open':
        return 'Weekly quiz';
      default:
        return 'Activity';
    }
  }

  static String _iconFor(String? eventType) {
    switch (eventType) {
      case 'complaint':
        return 'message-square-warning.svg';
      case 'ai_chat':
        return 'messages-square.svg';
      case 'practice_open':
        return 'users-round.svg';
      default:
        return 'bell.svg';
    }
  }
}
