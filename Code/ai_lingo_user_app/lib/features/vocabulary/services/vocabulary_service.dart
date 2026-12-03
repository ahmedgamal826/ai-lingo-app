import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../notifications/services/user_notifications_service.dart';

/// Stores vocabulary words under users/{uid}/vocabulary/{wordId}.
class VocabularyService {
  VocabularyService._();

  static final VocabularyService instance = VocabularyService._();

  static const String _legacyStorageKey = 'saved_vocabulary_words_v1';

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  CollectionReference<Map<String, dynamic>> get _wordsCollection {
    final user = _auth.currentUser;
    if (user == null) {
      throw StateError(
        'No authenticated Firebase user. Sign in before loading or saving vocabulary.',
      );
    }

    return _firestore
        .collection('users')
        .doc(user.uid)
        .collection('vocabulary');
  }

  /// Loads cloud words. If the cloud collection is empty, migrates the old
  /// SharedPreferences list once, then removes the old local copy.
  Future<List<Map<String, dynamic>>> getWords() async {
    var snapshot = await _wordsCollection.get();

    if (snapshot.docs.isEmpty) {
      await _migrateLegacyWordsIfPresent();
      snapshot = await _wordsCollection.get();
    }

    final words = snapshot.docs.map((doc) {
      return <String, dynamic>{...doc.data(), 'id': doc.id};
    }).toList();

    // Sort locally so older documents without createdAt do not break loading.
    words.sort((a, b) {
      final aDate = _dateFrom(a['createdAt']);
      final bDate = _dateFrom(b['createdAt']);
      if (aDate == null && bDate == null) return 0;
      if (aDate == null) return 1;
      if (bDate == null) return -1;
      return bDate.compareTo(aDate);
    });

    return words;
  }

  DateTime? _dateFrom(dynamic value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    return null;
  }

  Future<void> _migrateLegacyWordsIfPresent() async {
    final preferences = await SharedPreferences.getInstance();
    final legacyJson = preferences.getString(_legacyStorageKey);
    if (legacyJson == null || legacyJson.isEmpty) return;

    try {
      final decoded = jsonDecode(legacyJson);
      if (decoded is! List || decoded.isEmpty) return;

      final batch = _firestore.batch();
      final now = FieldValue.serverTimestamp();
      for (final item in decoded) {
        if (item is! Map) continue;
        final data = Map<String, dynamic>.from(item);
        data.remove('id');
        final ref = _wordsCollection.doc();
        batch.set(ref, {
          ...data,
          'word': data['word']?.toString() ?? '',
          'phonetic': data['phonetic']?.toString() ?? '',
          'meaning': data['meaning']?.toString() ?? '',
          'example': data['example']?.toString() ?? '',
          'favorite': data['favorite'] == true,
          'createdAt': now,
          'updatedAt': now,
        });
      }

      await batch.commit();
      await preferences.remove(_legacyStorageKey);
      debugPrint('Vocabulary migration completed: ${decoded.length} local items.');
    } catch (error, stackTrace) {
      debugPrint('Vocabulary migration failed: $error');
      debugPrintStack(stackTrace: stackTrace);
      rethrow;
    }
  }

  Future<String> addWord(Map<String, dynamic> data) async {
    final now = FieldValue.serverTimestamp();
    final doc = await _wordsCollection.add({
      ...data,
      'createdAt': now,
      'updatedAt': now,
    });
    final word = (data['word'] ?? data['term'] ?? 'a new word').toString();
    await UserNotificationsService.addForCurrentUser(
      title: 'New vocabulary word added',
      body: 'You added "$word" to your vocabulary.',
      type: 'vocabulary',
      relatedId: doc.id,
    );
    return doc.id;
  }

  Future<void> updateWord(String id, Map<String, dynamic> data) async {
    await _wordsCollection.doc(id).set({
      ...data,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Future<void> deleteWord(String id) async {
    await _wordsCollection.doc(id).delete();
  }
}
