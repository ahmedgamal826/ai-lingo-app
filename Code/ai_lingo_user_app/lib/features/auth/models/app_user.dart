import 'package:cloud_firestore/cloud_firestore.dart';

/// Firestore document: users/{uid}
class AppUser {
  final String uid;
  final String name;
  final String email;

  /// 'user' (learner app, created by sign up) | 'admin' (created by hand).
  final String role;

  const AppUser({
    required this.uid,
    required this.name,
    required this.email,
    required this.role,
  });

  bool get isAdmin => role == 'admin';

  factory AppUser.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? {};
    return AppUser(
      uid: doc.id,
      name: d['name'] ?? '',
      email: d['email'] ?? '',
      role: d['role'] ?? 'user',
    );
  }

  Map<String, dynamic> toMap() => {
    'uid': uid,
    'name': name,
    'email': email,
    'role': role,
  };
}
