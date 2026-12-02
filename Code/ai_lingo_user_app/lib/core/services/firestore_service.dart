import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

import '../../firebase_options.dart';

/// User-facing error from a Firestore access attempt.
class FirestoreServiceException implements Exception {
  const FirestoreServiceException(this.message, {this.code});

  final String message;
  final String? code;

  @override
  String toString() => message;
}

/// Result of a read-only Firestore connectivity check.
class FirestoreConnectionResult {
  const FirestoreConnectionResult({
    required this.success,
    required this.projectId,
    required this.firebaseInitialized,
    this.uid,
    this.userDocumentExists,
    this.userData,
    this.practiseDocCount,
    this.vocabularyDocCount,
    this.message,
  });

  final bool success;
  final String projectId;
  final bool firebaseInitialized;
  final String? uid;
  final bool? userDocumentExists;
  final Map<String, dynamic>? userData;
  final int? practiseDocCount;
  final int? vocabularyDocCount;
  final String? message;
}

/// Central Cloud Firestore access for the User App.
///
/// Expected paths (existing Firebase structure):
/// - `users/{uid}`
/// - `users/{uid}/practise`   (may be empty)
/// - `users/{uid}/vocabulary`
///
/// This service does **not** own business rules for Home/Practice.
/// Feature services should call it instead of using
/// `FirebaseFirestore.instance` directly.
class FirestoreService {
  FirestoreService._();

  static final FirestoreService instance = FirestoreService._();

  static const String usersCollection = 'users';
  static const String practiseSubcollection = 'practise';
  static const String vocabularySubcollection = 'vocabulary';
  static const Duration _timeout = Duration(seconds: 20);

  FirebaseFirestore get firestore => FirebaseFirestore.instance;

  FirebaseAuth get _auth => FirebaseAuth.instance;

  /// Firebase project this app is configured for (from FlutterFire options).
  String get configuredProjectId =>
      DefaultFirebaseOptions.currentPlatform.projectId;

  bool get isFirebaseInitialized => Firebase.apps.isNotEmpty;

  /// UID of the signed-in Firebase Auth user, or null.
  String? get currentUid {
    try {
      return _auth.currentUser?.uid;
    } catch (_) {
      return null;
    }
  }

  bool get isSignedIn {
    try {
      return _auth.currentUser != null;
    } catch (_) {
      return false;
    }
  }

  /// Requires a signed-in user. Never invents a static UID.
  String requireCurrentUid() {
    if (!isFirebaseInitialized) {
      throw const FirestoreServiceException(
        'Firebase is not initialized. Call Firebase.initializeApp first.',
        code: 'firebase-not-initialized',
      );
    }
    final uid = currentUid;
    if (uid == null || uid.isEmpty) {
      throw const FirestoreServiceException(
        'No signed-in user. Please log in before accessing Firestore.',
        code: 'unauthenticated',
      );
    }
    return uid;
  }

  DocumentReference<Map<String, dynamic>> userDocument([String? uid]) {
    final id = uid ?? requireCurrentUid();
    return firestore.collection(usersCollection).doc(id);
  }

  CollectionReference<Map<String, dynamic>> practiseCollection([
    String? uid,
  ]) {
    return userDocument(uid).collection(practiseSubcollection);
  }

  CollectionReference<Map<String, dynamic>> vocabularyCollection([
    String? uid,
  ]) {
    return userDocument(uid).collection(vocabularySubcollection);
  }

  /// Read-only fetch of `users/{uid}` for the current user.
  Future<DocumentSnapshot<Map<String, dynamic>>> getCurrentUserDocument() {
    return _guard(() => userDocument().get());
  }

  /// Lists documents under `users/{uid}/practise`.
  /// An empty subcollection is a valid success (count == 0).
  Future<QuerySnapshot<Map<String, dynamic>>> getPractiseDocuments({
    int? limit,
  }) {
    Query<Map<String, dynamic>> query = practiseCollection();
    if (limit != null) query = query.limit(limit);
    return _guard(() => query.get());
  }

  /// Lists documents under `users/{uid}/vocabulary`.
  Future<QuerySnapshot<Map<String, dynamic>>> getVocabularyDocuments({
    int? limit,
  }) {
    Query<Map<String, dynamic>> query = vocabularyCollection();
    if (limit != null) query = query.limit(limit);
    return _guard(() => query.get());
  }

  /// Read-only connectivity check against the live Firebase project.
  ///
  /// Does **not** write, update, or delete any data.
  /// Empty `practise` is reported as success with count 0.
  Future<FirestoreConnectionResult> verifyConnection() async {
    final projectId = configuredProjectId;
    final initialized = isFirebaseInitialized;

    if (!initialized) {
      return FirestoreConnectionResult(
        success: false,
        projectId: projectId,
        firebaseInitialized: false,
        message: 'Firebase is not initialized.',
      );
    }

    if (!isSignedIn) {
      return FirestoreConnectionResult(
        success: false,
        projectId: projectId,
        firebaseInitialized: true,
        message:
            'Firebase is initialized for "$projectId", but no user is signed in. Log in to verify Firestore reads.',
      );
    }

    final uid = requireCurrentUid();

    try {
      final userSnap = await getCurrentUserDocument();
      final practiseSnap = await getPractiseDocuments(limit: 20);
      final vocabularySnap = await getVocabularyDocuments(limit: 20);

      final data = userSnap.data();
      // Soft validation: if uid field exists it must match Auth UID.
      final storedUid = data?['uid']?.toString();
      if (storedUid != null &&
          storedUid.isNotEmpty &&
          storedUid != uid) {
        return FirestoreConnectionResult(
          success: false,
          projectId: projectId,
          firebaseInitialized: true,
          uid: uid,
          userDocumentExists: userSnap.exists,
          userData: data,
          practiseDocCount: practiseSnap.docs.length,
          vocabularyDocCount: vocabularySnap.docs.length,
          message:
              'User document uid mismatch (auth=$uid, doc=$storedUid).',
        );
      }

      return FirestoreConnectionResult(
        success: true,
        projectId: projectId,
        firebaseInitialized: true,
        uid: uid,
        userDocumentExists: userSnap.exists,
        userData: data,
        practiseDocCount: practiseSnap.docs.length,
        vocabularyDocCount: vocabularySnap.docs.length,
        message: userSnap.exists
            ? 'Connected to Firestore. User document found; practise has ${practiseSnap.docs.length} doc(s); vocabulary has ${vocabularySnap.docs.length} doc(s).'
            : 'Connected to Firestore. User document is missing for this UID; practise/vocabulary paths are reachable.',
      );
    } on FirestoreServiceException catch (e) {
      return FirestoreConnectionResult(
        success: false,
        projectId: projectId,
        firebaseInitialized: true,
        uid: uid,
        message: e.message,
      );
    }
  }

  /// Maps Firebase/network failures to a readable [FirestoreServiceException].
  static FirestoreServiceException mapException(Object error) {
    if (error is FirestoreServiceException) return error;
    if (error is TimeoutException) {
      return const FirestoreServiceException(
        'The request timed out. Please check your connection and try again.',
        code: 'timeout',
      );
    }
    if (error is FirebaseException) {
      switch (error.code) {
        case 'permission-denied':
          return const FirestoreServiceException(
            'Permission denied. Check Firestore security rules for this user.',
            code: 'permission-denied',
          );
        case 'not-found':
          return const FirestoreServiceException(
            'Firestore resource was not found.',
            code: 'not-found',
          );
        case 'unavailable':
        case 'network-request-failed':
          return const FirestoreServiceException(
            'Network error. Please check your internet connection.',
            code: 'unavailable',
          );
        case 'unauthenticated':
          return const FirestoreServiceException(
            'No signed-in user. Please log in again.',
            code: 'unauthenticated',
          );
        default:
          return FirestoreServiceException(
            error.message ?? 'Something went wrong while accessing Firestore.',
            code: error.code,
          );
      }
    }
    return FirestoreServiceException(
      error.toString(),
      code: 'unknown',
    );
  }

  /// Public guarded runner for feature services that reuse this client.
  Future<T> guardAction<T>(Future<T> Function() action) => _guard(action);

  Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action().timeout(_timeout);
    } catch (e) {
      throw mapException(e);
    }
  }
}
