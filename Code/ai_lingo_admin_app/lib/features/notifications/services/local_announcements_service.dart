import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/announcement_models.dart';
import 'announcements_service.dart';

/// Stores the sent announcements as one JSON string in SharedPreferences.
/// Every operation runs one after the other, so two calls can never
/// overwrite each other.
class LocalAnnouncementsService implements AnnouncementsService {
  LocalAnnouncementsService._();

  static final LocalAnnouncementsService _instance =
  LocalAnnouncementsService._();

  factory LocalAnnouncementsService() => _instance;

  static const String _key = 'announcements_v1';
  static const int maxAnnouncements = 100;

  Future<void> _queue = Future<void>.value();

  Future<T> _run<T>(Future<T> Function() task) {
    final result = _queue.then((_) => task());
    _queue = result.then((_) {}, onError: (_) {});
    return result;
  }

  Future<List<Announcement>> _read() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null) return [];
    try {
      return [
        for (final item in jsonDecode(raw) as List)
          Announcement.fromJson(item as Map<String, dynamic>),
      ];
    } catch (_) {
      // Corrupted value: start again with an empty list.
      return [];
    }
  }

  Future<void> _write(List<Announcement> list) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _key,
      jsonEncode([for (final a in list) a.toJson()]),
    );
  }

  @override
  Future<List<Announcement>> getAnnouncements() => _run(_read);

  @override
  Future<Announcement> send({
    required String title,
    required String message,
    required String category,
    required String priority,
    required int recipients,
  }) {
    return _run(() async {
      final now = DateTime.now().millisecondsSinceEpoch;
      final announcement = Announcement(
        id: 'ann-$now',
        title: title,
        message: message,
        category: category,
        priority: priority,
        sentAt: now,
        recipients: recipients,
      );
      final list = await _read();
      final updated = [announcement, ...list].take(maxAnnouncements).toList();
      await _write(updated);
      return announcement;
    });
  }
}