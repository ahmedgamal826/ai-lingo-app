/// One announcement that the admin sent to the learners.
class Announcement {
  const Announcement({
    required this.id,
    required this.title,
    required this.message,
    required this.category,
    required this.priority,
    required this.sentAt,
    required this.recipients,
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

  /// How many learners were notified.
  final int recipients;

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

  /// 1248 -> "1,248"
  static String count(int value) {
    final digits = value.toString();
    final buffer = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) buffer.write(',');
      buffer.write(digits[i]);
    }
    return buffer.toString();
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'message': message,
    'category': category,
    'priority': priority,
    'sentAt': sentAt,
    'recipients': recipients,
  };

  factory Announcement.fromJson(Map<String, dynamic> json) {
    return Announcement(
      id: json['id'] as String? ?? '',
      title: json['title'] as String? ?? '',
      message: json['message'] as String? ?? '',
      category: json['category'] as String? ?? 'Announcement',
      priority: json['priority'] as String? ?? 'Normal',
      sentAt: (json['sentAt'] as num?)?.toInt() ?? 0,
      recipients: (json['recipients'] as num?)?.toInt() ?? 0,
    );
  }
}