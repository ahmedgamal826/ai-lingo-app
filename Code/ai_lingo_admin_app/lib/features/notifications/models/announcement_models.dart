/// One announcement published by an admin.
class Announcement {
  const Announcement({
    required this.id,
    required this.title,
    required this.message,
    required this.category,
    required this.priority,
    required this.sentAt,
  });

  final String id;
  final String title;
  final String message;

  /// e.g. "Announcement", "Challenge", "Update", "Reminder"
  final String category;

  /// e.g. "Important", "Normal", "Low"
  final String priority;

  /// Milliseconds since epoch.
  final int sentAt;

  DateTime get sentDate => DateTime.fromMillisecondsSinceEpoch(sentAt);

  static const List<String> _months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];

  static String _time(DateTime d) {
    final hour = d.hour % 12 == 0 ? 12 : d.hour % 12;
    final minute = d.minute.toString().padLeft(2, '0');
    final period = d.hour < 12 ? 'AM' : 'PM';
    return '$hour:$minute $period';
  }

  /// e.g. "Nov 12, 9:00 AM"
  static String shortDate(DateTime d) =>
      '${_months[d.month - 1]} ${d.day}, ${_time(d)}';

  /// e.g. "Nov 12, 2026 at 9:00 AM"
  static String fullDate(DateTime d) =>
      '${_months[d.month - 1]} ${d.day}, ${d.year} at ${_time(d)}';

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'message': message,
    'category': category,
    'priority': priority,
    'sentAt': sentAt,
  };

  factory Announcement.fromJson(Map<String, dynamic> json) {
    return Announcement(
      id: json['id'] as String? ?? '',
      title: json['title'] as String? ?? '',
      message: json['message'] as String? ?? '',
      category: json['category'] as String? ?? 'Announcement',
      priority: json['priority'] as String? ?? 'Normal',
      sentAt: (json['sentAt'] as num?)?.toInt() ?? 0,
    );
  }
}