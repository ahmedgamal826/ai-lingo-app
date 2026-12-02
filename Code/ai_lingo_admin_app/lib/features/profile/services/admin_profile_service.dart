import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

/// The logged-in admin, preferably from Firestore `admin/{doc}`
/// (`email`, `name`). Falls back to Firebase Auth when the doc is missing.
class AdminProfile {
  const AdminProfile({
    required this.name,
    required this.email,
    this.ref,
  });

  /// Null when the profile is Auth-only (no writable admin document).
  final DocumentReference<Map<String, dynamic>>? ref;
  final String name;
  final String email;

  static const String role = 'Administrator';

  String get initials {
    final parts = name.trim().split(RegExp(r'\s+')).where((e) => e.isNotEmpty);
    if (parts.isEmpty) return '?';
    return parts.take(2).map((e) => e[0].toUpperCase()).join();
  }
}

class AdminProfileService {
  AdminProfileService._();
  static final AdminProfileService instance = AdminProfileService._();

  static const _timeout = Duration(seconds: 10);

  /// Resolves the current admin profile.
  ///
  /// Order: `admin/{uid}` → any `admin` doc with matching email → Auth-only.
  Future<AdminProfile?> load() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return null;

    final authEmail = user.email?.trim() ?? '';
    final authName = user.displayName?.trim();
    final fallbackName = (authName != null && authName.isNotEmpty)
        ? authName
        : (authEmail.contains('@') ? authEmail.split('@').first : 'Admin');

    try {
      final col = FirebaseFirestore.instance.collection('admin');

      var doc = await col.doc(user.uid).get().timeout(_timeout);
      if (!doc.exists) {
        final email = authEmail.toLowerCase();
        if (email.isNotEmpty) {
          final snap = await col
              .where('email', isEqualTo: email)
              .limit(1)
              .get()
              .timeout(_timeout);
          if (snap.docs.isEmpty) {
            final original = await col
                .where('email', isEqualTo: authEmail)
                .limit(1)
                .get()
                .timeout(_timeout);
            if (original.docs.isNotEmpty) doc = original.docs.first;
          } else {
            doc = snap.docs.first;
          }
        }
      }

      if (doc.exists) {
        final data = doc.data() ?? {};
        final email = (data['email'] as String?)?.trim().isNotEmpty == true
            ? data['email'] as String
            : authEmail;
        final name = (data['name'] as String?)?.trim().isNotEmpty == true
            ? data['name'] as String
            : fallbackName;
        return AdminProfile(ref: doc.reference, name: name, email: email);
      }
    } catch (error) {
      debugPrint('AdminProfileService.load Firestore fallback: $error');
    }

    return AdminProfile(name: fallbackName, email: authEmail);
  }

  /// Saves the display name. Firestore is best-effort; Auth always updates.
  Future<void> saveName(AdminProfile profile, String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw StateError('Name is required');
    }

    if (profile.ref != null) {
      try {
        await profile.ref!
            .set({'name': trimmed}, SetOptions(merge: true))
            .timeout(_timeout);
      } catch (error) {
        // Rules may deny admin doc writes; keep Auth in sync so UI still works.
        debugPrint('AdminProfileService.saveName Firestore skipped: $error');
      }
    }

    await FirebaseAuth.instance.currentUser?.updateDisplayName(trimmed);
    await FirebaseAuth.instance.currentUser?.reload();
  }
}
