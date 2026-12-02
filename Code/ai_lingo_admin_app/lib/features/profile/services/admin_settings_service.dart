import 'dart:convert';

import 'package:ai_lingo_admin_app/features/profile/services/admin_profile_service.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Notification switches.
///
/// Order: in-memory → SharedPreferences → optional Firestore sync.
class AdminSettings {
  const AdminSettings({
    this.newComplaints = true,
    this.userActivity = true,
    this.systemAlerts = false,
  });

  final bool newComplaints;
  final bool userActivity;
  final bool systemAlerts;

  AdminSettings copyWith({
    bool? newComplaints,
    bool? userActivity,
    bool? systemAlerts,
  }) => AdminSettings(
    newComplaints: newComplaints ?? this.newComplaints,
    userActivity: userActivity ?? this.userActivity,
    systemAlerts: systemAlerts ?? this.systemAlerts,
  );

  Map<String, dynamic> toMap() => {
    'newComplaints': newComplaints,
    'userActivity': userActivity,
    'systemAlerts': systemAlerts,
  };

  factory AdminSettings.fromMap(Map<String, dynamic> m) {
    const d = AdminSettings();
    return AdminSettings(
      newComplaints: m['newComplaints'] as bool? ?? d.newComplaints,
      userActivity: m['userActivity'] as bool? ?? d.userActivity,
      systemAlerts: m['systemAlerts'] as bool? ?? d.systemAlerts,
    );
  }
}

class AdminSettingsService {
  AdminSettingsService._();
  static final AdminSettingsService instance = AdminSettingsService._();

  static const _prefsKey = 'admin_settings_v1';

  /// Survives within the running app even if SharedPreferences channel is down.
  AdminSettings? _memory;

  Future<void> _saveLocal(AdminSettings s) async {
    _memory = s;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefsKey, jsonEncode(s.toMap()));
    } catch (error) {
      // Same channel-error class as url_launcher until a full rebuild.
      debugPrint('AdminSettingsService prefs save skipped: $error');
    }
  }

  Future<AdminSettings?> _loadLocal() async {
    if (_memory != null) return _memory;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefsKey);
      if (raw == null) return null;
      final map = jsonDecode(raw);
      if (map is Map<String, dynamic>) {
        return _memory = AdminSettings.fromMap(map);
      }
      if (map is Map) {
        return _memory = AdminSettings.fromMap(Map<String, dynamic>.from(map));
      }
    } catch (error) {
      debugPrint('AdminSettingsService prefs load skipped: $error');
    }
    return null;
  }

  Future<AdminSettings> load() async {
    final local = await _loadLocal();
    if (local != null) return local;

    try {
      final profile = await AdminProfileService.instance.load();
      final ref = profile?.ref;
      if (ref != null) {
        final snap = await ref.get().timeout(const Duration(seconds: 8));
        final map = snap.data()?['settings'];
        if (map is Map<String, dynamic>) {
          final settings = AdminSettings.fromMap(map);
          await _saveLocal(settings);
          return settings;
        }
        if (map is Map) {
          final settings =
              AdminSettings.fromMap(Map<String, dynamic>.from(map));
          await _saveLocal(settings);
          return settings;
        }
      }
    } catch (error) {
      debugPrint('AdminSettingsService.load Firestore skipped: $error');
    }

    return _memory ?? const AdminSettings();
  }

  /// Never throws to the UI. Keeps toggles in memory at minimum.
  Future<void> save(AdminSettings s) async {
    await _saveLocal(s);

    try {
      final profile = await AdminProfileService.instance.load();
      final ref = profile?.ref;
      if (ref == null) return;
      await ref
          .set({'settings': s.toMap()}, SetOptions(merge: true))
          .timeout(const Duration(seconds: 10));
    } catch (error) {
      debugPrint('AdminSettingsService.save Firestore skipped: $error');
    }
  }
}
