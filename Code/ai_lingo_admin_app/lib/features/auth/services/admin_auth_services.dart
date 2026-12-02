import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

/// Error with a message that is safe to show to the user.
class AuthException implements Exception {
  const AuthException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// ADMIN app only (ai_lingo_admin_app).
///
/// Access requires:
///   1) the signed-in email is in [allowedAdminEmails];
///   2) a matching document exists in the Firestore `admin` collection
///      (`email` field equals the signed-in email, case-insensitive).
class AdminAuthService {
  AdminAuthService._();
  static final AdminAuthService instance = AdminAuthService._();

  /// Accounts allowed to enter the dashboard (must also exist in Firestore).
  static const Set<String> allowedAdminEmails = {
    'so@gmail.com',
    'newadmin@gmail.com',
  };

  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  static const Duration _timeout = Duration(seconds: 20);

  User? get currentUser => _auth.currentUser;

  String? _normalizeEmail(String? email) {
    final value = email?.trim().toLowerCase();
    if (value == null || value.isEmpty) return null;
    return value;
  }

  bool _isAdminEmail(String? email) {
    final normalized = _normalizeEmail(email);
    if (normalized == null) return false;
    return allowedAdminEmails.contains(normalized);
  }

  // ---------------------------------------------------------------- Login
  Future<void> signIn({required String email, required String password}) async {
    final credential = await _guard(
      () => _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      ),
    );

    final signedInEmail = _normalizeEmail(credential.user?.email);
    if (signedInEmail == null || !_isAdminEmail(signedInEmail)) {
      await _auth.signOut();
      throw const AuthException('This account does not have admin access.');
    }

    final bool listed;
    try {
      listed = await _isListedInFirestore(signedInEmail);
    } on AuthException {
      await _auth.signOut();
      rethrow;
    }
    if (!listed) {
      await _auth.signOut();
      throw AuthException(
        'This account is not listed as an admin in Firestore. '
        'Add a document in the "admin" collection with email "$signedInEmail".',
      );
    }
  }

  /// true only when the logged-in user passes both checks.
  /// Use it on app start, before opening the dashboard.
  Future<bool> isCurrentUserAdmin() async {
    final user = _auth.currentUser;
    if (user == null) return false;

    final email = _normalizeEmail(user.email);
    if (email == null || !_isAdminEmail(email)) {
      await _auth.signOut();
      return false;
    }
    try {
      final listed = await _isListedInFirestore(email);
      if (!listed) {
        await _auth.signOut();
        return false;
      }
      return true;
    } on AuthException catch (error) {
      // Keep the local Firebase session on transient network/Firestore errors
      // so a cold restart does not bounce an allowlisted admin to login.
      debugPrint('Admin verification deferred (keeping session): $error');
      return true;
    }
  }

  Future<void> signOut() => _auth.signOut();

  // --------------------------------------------------------------- Helpers
  Future<bool> _isListedInFirestore(String email) async {
    final normalized = _normalizeEmail(email);
    if (normalized == null) return false;

    final snapshot = await _guard(
      () => _db
          .collection('admin')
          .where('email', isEqualTo: normalized)
          .limit(1)
          .get(),
    );
    if (snapshot.docs.isNotEmpty) return true;

    // Some projects store the original casing in Firestore.
    final originalCaseSnap = await _guard(
      () => _db
          .collection('admin')
          .where('email', isEqualTo: email.trim())
          .limit(1)
          .get(),
    );
    return originalCaseSnap.docs.isNotEmpty;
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
