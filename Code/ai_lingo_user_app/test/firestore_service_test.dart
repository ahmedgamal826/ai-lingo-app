import 'dart:async';

import 'package:ai_lingo_user_app/core/services/firestore_service.dart';
import 'package:ai_lingo_user_app/firebase_options.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('FirestoreService path constants', () {
    test('uses the existing Firestore structure names', () {
      expect(FirestoreService.usersCollection, 'users');
      expect(FirestoreService.practiseSubcollection, 'practise');
      expect(FirestoreService.vocabularySubcollection, 'vocabulary');
    });

    test('configured project id matches FlutterFire options', () {
      expect(
        DefaultFirebaseOptions.android.projectId,
        'ai-lingo-app',
      );
      expect(
        DefaultFirebaseOptions.ios.projectId,
        'ai-lingo-app',
      );
      expect(
        DefaultFirebaseOptions.web.projectId,
        'ai-lingo-app',
      );
    });
  });

  group('FirestoreService.mapException', () {
    test('maps permission-denied clearly', () {
      final mapped = FirestoreService.mapException(
        FirebaseException(
          plugin: 'cloud_firestore',
          code: 'permission-denied',
          message: 'Missing or insufficient permissions.',
        ),
      );
      expect(mapped.code, 'permission-denied');
      expect(mapped.message.toLowerCase(), contains('permission'));
    });

    test('maps network / unavailable clearly', () {
      final mapped = FirestoreService.mapException(
        FirebaseException(
          plugin: 'cloud_firestore',
          code: 'unavailable',
          message: 'Failed to get document because the client is offline.',
        ),
      );
      expect(mapped.code, 'unavailable');
      expect(mapped.message.toLowerCase(), contains('network'));
    });

    test('maps timeout clearly', () {
      final mapped = FirestoreService.mapException(
        TimeoutException('timed out'),
      );
      expect(mapped.code, 'timeout');
      expect(mapped.message.toLowerCase(), contains('timed out'));
    });
  });

  group('FirestoreService auth guard', () {
    test('requireCurrentUid fails clearly when Firebase is not ready', () {
      // Without Firebase.initializeApp this must not invent a UID.
      expect(
        () => FirestoreService.instance.requireCurrentUid(),
        throwsA(
          isA<FirestoreServiceException>().having(
            (e) => e.code,
            'code',
            anyOf('unauthenticated', 'firebase-not-initialized'),
          ),
        ),
      );
      expect(FirestoreService.instance.currentUid, isNull);
    });
  });
}
