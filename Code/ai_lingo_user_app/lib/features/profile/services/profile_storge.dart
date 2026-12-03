import 'package:ai_lingo_user_app/features/auth/models/app_user.dart';
import 'package:ai_lingo_user_app/features/progress/services/learner_progress_service.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The English level the learner picked, e.g. title "Intermediate", code "B1".
class SavedLevel {
  const SavedLevel(this.title, this.code);
  final String title;
  final String code;
}

/// Local copy of the learner profile (SharedPreferences).
///
/// Firestore stays the source of truth; this copy lets the app show the
/// profile instantly and work offline. Never store the password here.
class ProfileStorage {
  ProfileStorage._();

  static const String _uid = 'profile.uid';
  static const String _name = 'profile.name';
  static const String _email = 'profile.email';
  static const String _role = 'profile.role';
  static const String _level = 'profile.level';
  static const String _levelCode = 'profile.levelCode';

  /// Listen to this to show the level anywhere (see CurrentLevelChip).
  /// It updates automatically when the level is saved or cleared.
  static final ValueNotifier<SavedLevel?> level = ValueNotifier<SavedLevel?>(
    null,
  );

  static Future<SharedPreferences> get _prefs =>
      SharedPreferences.getInstance();

  /// Saves identity (+ level when we already know it).
  /// Called after login / sign up.
  static Future<void> saveUser(AppUser user) async {
    final p = await _prefs;
    await p.setString(_uid, user.uid);
    await p.setString(_name, user.name);
    await p.setString(_email, user.email);
    await p.setString(_role, user.role);
    if (user.level != null && user.levelCode != null) {
      await p.setString(_level, user.level!);
      await p.setString(_levelCode, user.levelCode!);
      level.value = SavedLevel(user.level!, user.levelCode!);
    }
  }

  /// Called from the level selection screen.
  static Future<void> saveLevel({
    required String title,
    required String code,
  }) async {
    final p = await _prefs;
    await p.setString(_level, title);
    await p.setString(_levelCode, code);
    level.value = SavedLevel(title, code);
  }

  /// Loads the saved level into [level]. Cheap, safe to call many times.
  static Future<void> loadLevel() async {
    final p = await _prefs;
    final title = p.getString(_level);
    final code = p.getString(_levelCode);
    level.value = (title != null && code != null)
        ? SavedLevel(title, code)
        : null;
  }

  /// true once the learner has chosen a level on this device.
  static Future<bool> hasLevel() async => (await getLevelCode()) != null;

  static Future<String?> getLevel() async => (await _prefs).getString(_level);

  static Future<String?> getLevelCode() async =>
      (await _prefs).getString(_levelCode);

  /// The stored profile, or null when nobody is logged in on this device.
  static Future<AppUser?> getUser() async {
    final p = await _prefs;
    final uid = p.getString(_uid);
    if (uid == null) return null;
    return AppUser(
      uid: uid,
      name: p.getString(_name) ?? '',
      email: p.getString(_email) ?? '',
      role: p.getString(_role) ?? 'user',
      level: p.getString(_level),
      levelCode: p.getString(_levelCode),
    );
  }

  /// Called on logout.
  static Future<void> clear() async {
    final p = await _prefs;
    for (final key in [_uid, _name, _email, _role, _level, _levelCode]) {
      await p.remove(key);
    }
    level.value = null;
    // Drop in-memory Home/Progress stats so the next account never sees them.
    LearnerProgressService.instance.clear();
  }
}
