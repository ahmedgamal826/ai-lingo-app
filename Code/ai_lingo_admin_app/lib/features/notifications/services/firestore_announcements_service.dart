
import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/announcement_models.dart';
import 'announcements_service.dart';

class FirestoreAnnouncementsService implements AnnouncementsService {
  FirestoreAnnouncementsService({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  static const Duration _requestTimeout = Duration(seconds: 15);

  /// Returns the announcements collection belonging to the signed-in admin.
  Future<CollectionReference<Map<String, dynamic>>>
      _getAnnouncementsCollection() async {
    final user = _auth.currentUser;

    if (user == null) {
      throw StateError(
        'You must sign in as an admin before publishing.',
      );
    }

    final email = user.email?.trim().toLowerCase();

    if (email == null || email.isEmpty) {
      throw StateError(
        'The signed-in admin account has no email.',
      );
    }

    final adminSnapshot = await _firestore
        .collection('admin')
        .where('email', isEqualTo: email)
        .limit(1)
        .get()
        .timeout(_requestTimeout);

    if (adminSnapshot.docs.isEmpty) {
      throw StateError(
        'The signed-in account was not found in the admin collection.',
      );
    }

    return adminSnapshot.docs.first.reference.collection('announcements');
  }

  @override
  Future<Announcement> send({
    required String title,
    required String message,
    required String category,
    required String priority,
  }) async {
    final cleanTitle = title.trim();
    final cleanMessage = message.trim();

    if (cleanTitle.isEmpty || cleanMessage.isEmpty) {
      throw ArgumentError(
        'Announcement title and message are required.',
      );
    }

    final user = _auth.currentUser;

    if (user == null) {
      throw StateError(
        'You must sign in as an admin before publishing.',
      );
    }

    final collection = await _getAnnouncementsCollection();

    final document = collection.doc();
    final now = DateTime.now();

    await document.set({
      'id': document.id,
      'title': cleanTitle,
      'message': cleanMessage,
      'category': category,
      'priority': priority,
      'targetAudience': 'all',
      'status': 'published',
      'deliveryType': 'in_app',
      'adminUid': user.uid,
      'adminEmail': user.email,
      'createdAt': FieldValue.serverTimestamp(),
      'sentAt': FieldValue.serverTimestamp(),
    }).timeout(_requestTimeout);

    return Announcement(
      id: document.id,
      title: cleanTitle,
      message: cleanMessage,
      category: category,
      priority: priority,
      sentAt: now.millisecondsSinceEpoch,
    );
  }

  @override
  Future<List<Announcement>> getAnnouncements() async {
    final collection = await _getAnnouncementsCollection();

    final snapshot = await collection
        .orderBy('sentAt', descending: true)
        .get()
        .timeout(_requestTimeout);

    return snapshot.docs.map((doc) {
      final data = doc.data();

      final timestamp = data['sentAt'] as Timestamp?;

      return Announcement(
        id: doc.id,
        title: data['title'] as String? ?? '',
        message: data['message'] as String? ?? '',
        category: data['category'] as String? ?? '',
        priority: data['priority'] as String? ?? '',
        sentAt: timestamp?.millisecondsSinceEpoch ??
            DateTime.now().millisecondsSinceEpoch,
      );
    }).toList();
  }
}
