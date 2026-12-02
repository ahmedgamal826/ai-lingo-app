import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Notification switches. Stored in Firestore: users/{uid}.settings
/// (SharedPreferences is only an offline cache).
class AppSettings {
  const AppSettings({
    this.practiceReminders = true,
    this.weeklyUpdates = true,
    this.announcements = false,
  });

  final bool practiceReminders;
  final bool weeklyUpdates;
  final bool announcements;

  AppSettings copyWith({
    bool? practiceReminders,
    bool? weeklyUpdates,
    bool? announcements,
  }) => AppSettings(
    practiceReminders: practiceReminders ?? this.practiceReminders,
    weeklyUpdates: weeklyUpdates ?? this.weeklyUpdates,
    announcements: announcements ?? this.announcements,
  );

  Map<String, dynamic> toMap() => {
    'practiceReminders': practiceReminders,
    'weeklyUpdates': weeklyUpdates,
    'announcements': announcements,
  };

  factory AppSettings.fromMap(Map<String, dynamic> m) {
    const d = AppSettings();
    return AppSettings(
      practiceReminders: m['practiceReminders'] as bool? ?? d.practiceReminders,
      weeklyUpdates: m['weeklyUpdates'] as bool? ?? d.weeklyUpdates,
      announcements: m['announcements'] as bool? ?? d.announcements,
    );
  }
}

class SettingsStorage {
  SettingsStorage._();

  static const _cache = 'settings.cache';

  static DocumentReference<Map<String, dynamic>> _doc() {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw StateError('Not logged in');
    return FirebaseFirestore.instance.collection('users').doc(user.uid);
  }

  static Future<AppSettings> load() async {
    final p = await SharedPreferences.getInstance();
    try {
      final snap = await _doc().get().timeout(const Duration(seconds: 5));
      final map = snap.data()?['settings'];
      if (map is Map<String, dynamic>) {
        final s = AppSettings.fromMap(map);
        await p.setString(_cache, _encode(s));
        return s;
      }
      return const AppSettings();
    } catch (_) {
      final c = p.getString(_cache);
      return c == null ? const AppSettings() : _decode(c);
    }
  }

  /// Throws when Firestore cannot be reached.
  static Future<void> save(AppSettings s) async {
    await _doc()
        .set({'settings': s.toMap()}, SetOptions(merge: true))
        .timeout(const Duration(seconds: 10));
    (await SharedPreferences.getInstance()).setString(_cache, _encode(s));
  }

  static String _encode(AppSettings s) =>
      '${s.practiceReminders ? 1 : 0}${s.weeklyUpdates ? 1 : 0}${s.announcements ? 1 : 0}';

  static AppSettings _decode(String c) => c.length < 3
      ? const AppSettings()
      : AppSettings(
          practiceReminders: c[0] == '1',
          weeklyUpdates: c[1] == '1',
          announcements: c[2] == '1',
        );
}
