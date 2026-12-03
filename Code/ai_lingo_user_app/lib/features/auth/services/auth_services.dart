
import 'dart:async';

import 'package:ai_lingo_user_app/features/auth/models/app_user.dart';
import 'package:ai_lingo_user_app/features/leaderboard/services/leaderboard_public_write.dart';
import 'package:ai_lingo_user_app/features/leaderboard/services/leaderboard_service.dart';
import 'package:ai_lingo_user_app/features/profile/services/profile_storge.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

// Error with a message that is safe to show to the user.
class AuthException implements Exception {
  const AuthException(this.message);

  final String message;

  @override
  String toString() => message;
}

// All Firebase calls of the auth flow live here, so the screens only call
// AuthService.instance.xxx() and never import Firebase directly.
//
// Firestore document: users/{uid}
//   { uid, name, email, role, level, levelCode, Quiz, Points, createdAt, updatedAt }
//   role: "user" (sign up in this app) | "admin" (created by hand)
class AuthService {
  AuthService._();

  static final AuthService instance = AuthService._();

  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  // A request that takes longer than this fails instead of spinning forever.
  static const Duration _timeout = Duration(seconds: 20);

  User? get currentUser => _auth.currentUser;

  // ---------------------------------------------------------------- Login
  // Learner app only: admin accounts are rejected here.
  Future<AppUser> signIn({
    required String email,
    required String password,
  }) async {
    final credential = await _guard(
          () => _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      ),
    );

    final AppUser appUser;
    try {
      appUser = await _fetchAppUser(credential.user!);
    } on AuthException {
      await _auth.signOut();
      rethrow;
    }

    if (appUser.isAdmin) {
      await _auth.signOut();
      throw const AuthException(
        'This is an admin account. Please use the admin app to log in.',
      );
    }

    await ProfileStorage.saveUser(appUser);
    return appUser;
  }

  // -------------------------------------------------------------- Sign up
  Future<void> signUp({
    required String name,
    required String email,
    required String password,
  }) async {
    // 1) The account itself (Firebase Auth).
    final credential = await _guard(
          () => _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      ),
    );
    final user = credential.user!;

    // 2) Display name: nice to have, never blocks the flow.
    try {
      await user
          .updateDisplayName(name.trim())
          .timeout(const Duration(seconds: 10));
    } catch (e) {
      debugPrint('updateDisplayName failed: $e');
    }

    // 2b) Local copy of the profile (SharedPreferences).
    await ProfileStorage.saveUser(
      AppUser(
        uid: user.uid,
        name: name.trim(),
        email: email.trim(),
        role: 'user',
      ),
    );

    // 3) Create the Firestore profile document.
    // Quiz and Points start at zero for every new user.
    // This write is intentionally not awaited to avoid blocking sign up.
    _db
        .collection('users')
        .doc(user.uid)
        .set({
      'uid': user.uid,
      'name': name.trim(),
      'email': email.trim(),
      'role': 'user',
      'level': null,
      'levelCode': null,
      'Quiz': 0,
      'Points': 0,
      'createdAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true))
        .catchError((Object e) {
      debugPrint('Creating users/${user.uid} failed: $e');
    });

    // 4) Public leaderboard stub (zeros). Rankings hide until first quiz.
    // Fire-and-forget; requires Console rules that allow create on own uid.
    _db
        .collection(LeaderboardService.collectionPath)
        .doc(user.uid)
        .set(
          LeaderboardPublicWrite.registrationPayload(
            uid: user.uid,
            displayName: name.trim(),
          ),
          SetOptions(merge: true),
        )
        .catchError((Object e) {
      debugPrint('Creating leaderboard/${user.uid} failed: $e');
    });
  }

  // ------------------------------------------------------- Forgot password
  Future<void> sendPasswordReset(String email) {
    return _guard(() => _auth.sendPasswordResetEmail(email: email.trim()));
  }

  // ------------------------------------------------------ English level
  // [title] e.g. "Intermediate", [code] e.g. "B1".
  Future<void> saveLevel({
    required String title,
    required String code,
  }) {
    final user = _auth.currentUser;
    if (user == null) {
      throw const AuthException('Your session expired. Please log in again.');
    }

    return _guard(
          () => _db.collection('users').doc(user.uid).set({
        'uid': user.uid,
        'name': user.displayName,
        'email': user.email,
        'role': 'user',
        'level': title,
        'levelCode': code,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true)),
    );
  }

  Future<void> signOut() async {
    await ProfileStorage.clear();
    await _auth.signOut();
  }

  // The logged-in user's profile (for the profile feature), or null.
  Future<AppUser?> currentAppUser() async {
    final user = _auth.currentUser;
    if (user == null) return null;
    return _fetchAppUser(user);
  }

  // --------------------------------------------------------------- Helpers
  // Reads users/{uid}. A missing document counts as a normal "user".
  Future<AppUser> _fetchAppUser(User user) async {
    final doc = await _guard(
          () => _db.collection('users').doc(user.uid).get(),
    );

    if (!doc.exists) {
      return AppUser(
        uid: user.uid,
        name: user.displayName ?? '',
        email: user.email ?? '',
        role: 'user',
      );
    }

    return AppUser.fromDoc(doc);
  }

  // Runs [action] with a timeout and turns Firebase errors into
  // [AuthException]s with a readable message.
  Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action().timeout(_timeout);
    } on TimeoutException {
      throw const AuthException(
        'The request timed out. Please check your connection and try again.',
      );
    } on FirebaseAuthException catch (e) {
      throw AuthException(_message(e));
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

  String _message(FirebaseAuthException e) {
    switch (e.code) {
      case 'invalid-email':
        return 'The email address is not valid.';
      case 'user-disabled':
        return 'This account has been disabled.';
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
        return 'Incorrect email or password.';
      case 'email-already-in-use':
        return 'An account already exists for this email.';
      case 'weak-password':
        return 'Please choose a stronger password.';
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
