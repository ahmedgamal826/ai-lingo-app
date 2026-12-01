import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

/// Error with a message that is safe to show to the user.
class AuthException implements Exception {
  const AuthException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// ADMIN app only (ai_lingo_admin_app).
///
/// The dashboard accepts ONE account only: [adminEmail].
/// Two checks must pass:
///   1) the signed-in email is exactly [adminEmail];
///   2) a document with that email exists in the Firestore "admin" collection.
class AdminAuthService {
  AdminAuthService._();
  static final AdminAuthService instance = AdminAuthService._();

  /// The ONLY account allowed into the dashboard.
  static const String adminEmail = 'newadmin@gmail.com';

  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  static const Duration _timeout = Duration(seconds: 20);

  User? get currentUser => _auth.currentUser;

  bool _isAdminEmail(String? email) =>
      email?.trim().toLowerCase() == adminEmail;

  // ---------------------------------------------------------------- Login
  Future<void> signIn({required String email, required String password}) async {
    final credential = await _guard(
      () => _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      ),
    );

    // 1) Only this email gets in, whatever the account/password is.
    if (!_isAdminEmail(credential.user?.email)) {
      await _auth.signOut();
      throw const AuthException('This account does not have admin access.');
    }

    // 2) It must also be listed in Firestore.
    final bool listed;
    try {
      listed = await _isListedInFirestore();
    } on AuthException {
      await _auth.signOut();
      rethrow;
    }
    if (!listed) {
      await _auth.signOut();
      throw const AuthException(
        'This account is not listed as an admin in Firestore.',
      );
    }
  }

  /// true only when the logged-in user passes both checks.
  /// Use it on app start, before opening the dashboard.
  Future<bool> isCurrentUserAdmin() async {
    final user = _auth.currentUser;
    if (user == null) return false;

    if (!_isAdminEmail(user.email)) {
      await _auth.signOut();
      return false;
    }
    try {
      final listed = await _isListedInFirestore();
      if (!listed) await _auth.signOut();
      return listed;
    } on AuthException {
      return false; // could not verify (offline ...) -> stay out
    }
  }

  Future<void> signOut() => _auth.signOut();

  // --------------------------------------------------------------- Helpers
  Future<bool> _isListedInFirestore() async {
    final snapshot = await _guard(
      () => _db
          .collection('admin')
          .where('email', isEqualTo: adminEmail)
          .limit(1)
          .get(),
    );
    return snapshot.docs.isNotEmpty;
  }

  Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action().timeout(_timeout);
    } on TimeoutException {
      throw const AuthException(
        'The request timed out. Please check your connection and try again.',
      );
    } on FirebaseAuthException catch (e) {
      throw AuthException(_authMessage(e));
    } on FirebaseException catch (e) {
      throw AuthException(_firestoreMessage(e));
    }
  }

  String _firestoreMessage(FirebaseException e) {
    switch (e.code) {
      case 'permission-denied':
        return 'Permission denied. Check your Firestore security rules.';
      case 'not-found':
        return 'Firestore database was not found. Create it in the Firebase console.';
      case 'unavailable':
        return 'Service unavailable. Please check your connection.';
      default:
        return e.message ?? 'Something went wrong. Please try again.';
    }
  }

  String _authMessage(FirebaseAuthException e) {
    switch (e.code) {
      case 'invalid-email':
        return 'The email address is not valid.';
      case 'user-disabled':
        return 'This account has been disabled.';
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
        return 'Incorrect email or password.';
      case 'too-many-requests':
        return 'Too many attempts. Please try again later.';
      case 'network-request-failed':
        return 'No internet connection. Please check your network.';
      case 'operation-not-allowed':
        return 'Email/password sign-in is not enabled for this project.';
      default:
        return e.message ?? 'Something went wrong. Please try again.';
    }
  }
}
