class NotificationData {
  NotificationData({
    required this.title,
    required this.category,
    required this.description,
    required this.date,
    required this.icon,
    required this.unread,
    required this.type,
  });

  final String title;
  final String category;
  final String description;
  final String date;
  final String icon;
  bool unread;
  String type;

  Map<String, dynamic> toJson() => {
        'title': title,
        'category': category,
        'description': description,
        'date': date,
        'icon': icon,
        'unread': unread,
        'type': type,
      };

  factory NotificationData.fromJson(Map<String, dynamic> json) {
    return NotificationData(
      title: json['title'] as String? ?? '',
      category: json['category'] as String? ?? '',
      description: json['description'] as String? ?? '',
      date: json['date'] as String? ?? '',
      icon: json['icon'] as String? ?? '',
      unread: json['unread'] as bool? ?? false,
      type: json['type'] as String? ?? 'Read',
    );
  }
}
