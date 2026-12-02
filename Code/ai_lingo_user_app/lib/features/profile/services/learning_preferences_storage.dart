import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Learning preferences + extra profile fields.
/// Stored in Firestore: users/{uid}.preferences and users/{uid}.university
/// (SharedPreferences is only an offline cache).
class LearningPrefs {
  const LearningPrefs({
    this.goal = 'Speak confidently in everyday life',
    this.dailyMinutes = 15,
    this.topics = const ['Everyday life', 'Travel'],
    this.reminderHour = 19,
    this.reminderMinute = 0,
  });

  final String goal;
  final int dailyMinutes;
  final List<String> topics;
  final int reminderHour;
  final int reminderMinute;

  /// "7:00 PM · Every day"
  String get reminderLabel {
    final h12 = reminderHour % 12 == 0 ? 12 : reminderHour % 12;
    final mm = reminderMinute.toString().padLeft(2, '0');
    final suffix = reminderHour >= 12 ? 'PM' : 'AM';
    return '$h12:$mm $suffix · Every day';
  }

  Map<String, dynamic> toMap() => {
    'goal': goal,
    'dailyMinutes': dailyMinutes,
    'topics': topics,
    'reminderHour': reminderHour,
    'reminderMinute': reminderMinute,
  };

  factory LearningPrefs.fromMap(Map<String, dynamic> m) {
    const d = LearningPrefs();
    return LearningPrefs(
      goal: m['goal'] as String? ?? d.goal,
      dailyMinutes: (m['dailyMinutes'] as num?)?.toInt() ?? d.dailyMinutes,
      topics: (m['topics'] as List?)?.cast<String>() ?? d.topics,
      reminderHour: (m['reminderHour'] as num?)?.toInt() ?? d.reminderHour,
      reminderMinute:
          (m['reminderMinute'] as num?)?.toInt() ?? d.reminderMinute,
    );
  }
}

class LearningPrefsStorage {
  LearningPrefsStorage._();

  static const _cacheKey = 'prefs.cache';
  static const _universityKey = 'profile.university';
  static const _readTimeout = Duration(seconds: 5);
  static const _writeTimeout = Duration(seconds: 10);

  static DocumentReference<Map<String, dynamic>> _doc() {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw StateError('Not logged in');
    return FirebaseFirestore.instance.collection('users').doc(user.uid);
  }

  /// Firestore first; falls back to the cached copy when offline.
  static Future<LearningPrefs> load() async {
    final p = await SharedPreferences.getInstance();
    try {
      final snap = await _doc().get().timeout(_readTimeout);
      final map = snap.data()?['preferences'];
      if (map is Map<String, dynamic>) {
        final prefs = LearningPrefs.fromMap(map);
        await p.setString(_cacheKey, _encode(prefs));
        return prefs;
      }
      return const LearningPrefs();
    } catch (_) {
      final cached = p.getString(_cacheKey);
      return cached == null ? const LearningPrefs() : _decode(cached);
    }
  }

  /// Throws when Firestore cannot be reached (so the screen can tell the user).
  static Future<void> save(LearningPrefs v) async {
    await _doc()
        .set({'preferences': v.toMap()}, SetOptions(merge: true))
        .timeout(_writeTimeout);
    (await SharedPreferences.getInstance()).setString(_cacheKey, _encode(v));
  }

  static Future<String> loadUniversity() async {
    final p = await SharedPreferences.getInstance();
    try {
      final snap = await _doc().get().timeout(_readTimeout);
      final value = snap.data()?['university'] as String? ?? '';
      await p.setString(_universityKey, value);
      return value;
    } catch (_) {
      return p.getString(_universityKey) ?? '';
    }
  }

  static Future<void> saveUniversity(String value) async {
    await _doc()
        .set({'university': value}, SetOptions(merge: true))
        .timeout(_writeTimeout);
    (await SharedPreferences.getInstance()).setString(_universityKey, value);
  }

  // Tiny cache encoding (goal|minutes|hour|minute|topic,topic)
  static String _encode(LearningPrefs v) => [
    v.goal,
    v.dailyMinutes,
    v.reminderHour,
    v.reminderMinute,
    v.topics.join(','),
  ].join('|');

  static LearningPrefs _decode(String s) {
    final a = s.split('|');
    if (a.length < 5) return const LearningPrefs();
    return LearningPrefs(
      goal: a[0],
      dailyMinutes: int.tryParse(a[1]) ?? 15,
      reminderHour: int.tryParse(a[2]) ?? 19,
      reminderMinute: int.tryParse(a[3]) ?? 0,
      topics: a[4].isEmpty ? const [] : a[4].split(','),
    );
  }
}
