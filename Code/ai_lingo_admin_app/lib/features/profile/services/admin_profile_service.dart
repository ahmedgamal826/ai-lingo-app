import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

/// The logged-in admin, read from the Firestore "admin" collection
/// (admin/{uid} -> { email, name }).
class AdminProfile {
  const AdminProfile({
    required this.ref,
    required this.name,
    required this.email,
  });

  final DocumentReference<Map<String, dynamic>> ref;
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

  /// Finds the admin document of the current user (id = uid, or the field
  /// "id"/"uid" = uid, or the same email). Returns null when not found.
  Future<AdminProfile?> load() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return null;
    final col = FirebaseFirestore.instance.collection('admin');

    var doc = await col.doc(user.uid).get().timeout(_timeout);
    if (!doc.exists) {
      final email = user.email?.trim().toLowerCase() ?? '';
      final snap = await col
          .where('email', isEqualTo: email)
          .limit(5)
          .get()
          .timeout(_timeout);
      final matches = snap.docs.where(
        (d) => d.data()['id'] == user.uid || d.data()['uid'] == user.uid,
      );
      if (matches.isEmpty) return null;
      doc = matches.first;
    }

    final data = doc.data() ?? {};
    final email = (data['email'] as String?) ?? user.email ?? '';
    final name = (data['name'] as String?)?.trim().isNotEmpty == true
        ? data['name'] as String
        : (user.displayName?.trim().isNotEmpty == true
              ? user.displayName!
              : email.split('@').first);
    return AdminProfile(ref: doc.reference, name: name, email: email);
  }

  /// Saves the name (throws when Firestore cannot be reached).
  Future<void> saveName(AdminProfile profile, String name) async {
    await profile.ref
        .set({'name': name}, SetOptions(merge: true))
        .timeout(_timeout);
    await FirebaseAuth.instance.currentUser?.updateDisplayName(name);
  }

  /// Sends a password-reset link to the admin's email.
  Future<void> sendPasswordReset() async {
    final email = FirebaseAuth.instance.currentUser?.email;
    if (email == null) throw StateError('No email');
    await FirebaseAuth.instance.sendPasswordResetEmail(email: email);
  }
}
