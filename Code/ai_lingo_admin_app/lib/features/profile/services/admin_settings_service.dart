import 'package:ai_lingo_admin_app/features/profile/services/admin_profile_service.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

/// Notification switches, stored in admin/{uid}.settings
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

  AdminProfile? _profile; // remembers the admin document

  Future<AdminProfile?> _doc() async =>
      _profile ??= await AdminProfileService.instance.load();

  Future<AdminSettings> load() async {
    try {
      final p = await _doc();
      if (p == null) return const AdminSettings();
      final snap = await p.ref.get().timeout(const Duration(seconds: 8));
      final map = snap.data()?['settings'];
      return map is Map<String, dynamic>
          ? AdminSettings.fromMap(map)
          : const AdminSettings();
    } catch (_) {
      return const AdminSettings();
    }
  }

  /// Throws when it cannot be saved.
  Future<void> save(AdminSettings s) async {
    final p = await _doc();
    if (p == null) throw StateError('Admin document not found');
    await p.ref
        .set({'settings': s.toMap()}, SetOptions(merge: true))
        .timeout(const Duration(seconds: 10));
  }
}
