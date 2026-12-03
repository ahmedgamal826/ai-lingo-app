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
  static const int _firestoreBatchLimit = 450;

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

  /// Creates an in-app notification for every learner at the exact path
  /// consumed by UserNotificationsService:
  /// users/{uid}/notifications/{announcementId}.
  Future<void> _deliverToAllUsers({
    required String announcementId,
    required String title,
    required String message,
    required String category,
    required String priority,
  }) async {
    final usersSnapshot = await _firestore
        .collection('users')
        .get()
        .timeout(_requestTimeout);

    final users = usersSnapshot.docs;
    for (var start = 0; start < users.length; start += _firestoreBatchLimit) {
      final end = (start + _firestoreBatchLimit < users.length)
          ? start + _firestoreBatchLimit
          : users.length;
      final batch = _firestore.batch();

      for (final userDoc in users.sublist(start, end)) {
        final notificationRef = userDoc.reference
            .collection('notifications')
            .doc(announcementId);

        batch.set(notificationRef, {
          'title': title,
          'body': message,
          'type': 'announcement',
          'relatedId': announcementId,
          'status': 'published',
          'category': category,
          'priority': priority,
          'isRead': false,
          'createdAt': FieldValue.serverTimestamp(),
        });
      }

      await batch.commit().timeout(_requestTimeout);
    }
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

    // Keep the existing admin announcement record and its schema intact.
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

    // Fan out the published announcement into each user's existing
    // notifications subcollection. The same document ID prevents duplicate
    // notification documents if delivery is retried.
    await _deliverToAllUsers(
      announcementId: document.id,
      title: cleanTitle,
      message: cleanMessage,
      category: category,
      priority: priority,
    );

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
