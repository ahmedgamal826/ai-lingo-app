import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../widgets/notification_data.dart';

class FirestoreAdminNotificationsService {
  FirestoreAdminNotificationsService({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  })  : _db = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _db;
  final FirebaseAuth _auth;

  CollectionReference<Map<String, dynamic>> get _events =>
      _db.collection('adminNotificationEvents');

  Future<void> _ensureAdminSignedIn() async {
    final user = _auth.currentUser;
    if (user == null) throw StateError('Admin is not signed in.');

    // The admin document ID is the authenticated user's UID.
    final adminDoc = await _db.collection('admin').doc(user.uid).get();
    if (!adminDoc.exists) {
      throw StateError('The signed-in account is not an admin.');
    }
  }

  Stream<List<NotificationData>> watchNotifications() async* {
    await _ensureAdminSignedIn();
    yield* _events.snapshots().map((snapshot) {
      final docs = snapshot.docs.toList()
        ..sort((a, b) => _timestamp(b.data()).compareTo(_timestamp(a.data())));

      final practiceByDay = <String, List<QueryDocumentSnapshot<Map<String, dynamic>>>>{};
      final ordinaryDocs = <QueryDocumentSnapshot<Map<String, dynamic>>>[];

      for (final doc in docs) {
        final data = doc.data();
        if (data['type'] == 'practice_open') {
          final timestamp = data['createdAt'] is Timestamp
              ? (data['createdAt'] as Timestamp).toDate()
              : null;
          final day = (data['practiceDate'] ??
                  (timestamp == null ? '' : _dayKey(timestamp)))
              .toString();
          if (day.isNotEmpty) {
            practiceByDay.putIfAbsent(day, () => []).add(doc);
          } else {
            ordinaryDocs.add(doc);
          }
        } else {
          ordinaryDocs.add(doc);
        }
      }

      final items = ordinaryDocs.map(NotificationData.fromFirestore).toList();

      for (final entry in practiceByDay.entries) {
        final events = entry.value;
        final uniqueStudents = events
            .map((doc) => (doc.data()['userId'] ?? doc.id).toString())
            .toSet();
        final latest = events.first;
        final latestData = latest.data();
        final timestamp = latestData['createdAt'] is Timestamp
            ? (latestData['createdAt'] as Timestamp).toDate()
            : null;
        final unread = events.any((doc) => doc.data()['isRead'] != true);
        final latestName = (latestData['userName'] ?? 'Student').toString();

        items.add(NotificationData(
          id: 'practice_open_${entry.key}',
          title: '${uniqueStudents.length} students opened Practice',
          category: 'Practice · Daily activity',
          description:
              '${uniqueStudents.length} unique student(s) opened Practice on ${entry.key}. Latest: $latestName.',
          date: timestamp == null ? entry.key : _formatDate(timestamp),
          icon: 'users-round.svg',
          unread: unread,
          type: unread ? 'Unread' : 'Read',
          sortAt: timestamp,
        ));
      }

      items.sort((a, b) =>
          (b.sortAt ?? DateTime(2000)).compareTo(a.sortAt ?? DateTime(2000)));
      return items;
    });
  }

  int _timestamp(Map<String, dynamic> data) {
    final value = data['createdAt'];
    return value is Timestamp ? value.millisecondsSinceEpoch : 0;
  }

  String _dayKey(DateTime value) =>
      '${value.year.toString().padLeft(4, '0')}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}';

  String _formatDate(DateTime value) {
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    final hour = value.hour % 12 == 0 ? 12 : value.hour % 12;
    final minute = value.minute.toString().padLeft(2, '0');
    return '${months[value.month - 1]} ${value.day} · $hour:$minute ${value.hour >= 12 ? 'PM' : 'AM'}';
  }

  Future<void> markAsRead(String id) async {
    if (id.isEmpty) return;
    await _ensureAdminSignedIn();

    if (id.startsWith('practice_open_')) {
      final day = id.substring('practice_open_'.length);
      final snapshot = await _events.where('type', isEqualTo: 'practice_open').get();
      final matching = snapshot.docs.where((doc) {
        final data = doc.data();
        final timestamp = data['createdAt'] is Timestamp
            ? (data['createdAt'] as Timestamp).toDate()
            : null;
        final eventDay = (data['practiceDate'] ??
                (timestamp == null ? '' : _dayKey(timestamp)))
            .toString();
        return eventDay == day;
      });
      await _markDocumentsRead(matching);
      return;
    }

    await _events.doc(id).update({
      'isRead': true,
      'readAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> deleteNotification(String id) async {
    if (id.isEmpty) return;
    await _ensureAdminSignedIn();

    // Practice notifications are grouped by day in the UI, so delete every
    // underlying event represented by that grouped notification.
    if (id.startsWith('practice_open_')) {
      final day = id.substring('practice_open_'.length);
      final snapshot = await _events.where('type', isEqualTo: 'practice_open').get();
      final matching = snapshot.docs.where((doc) {
        final data = doc.data();
        final timestamp = data['createdAt'] is Timestamp
            ? (data['createdAt'] as Timestamp).toDate()
            : null;
        final eventDay = (data['practiceDate'] ??
                (timestamp == null ? '' : _dayKey(timestamp)))
            .toString();
        return eventDay == day;
      }).toList();

      for (var start = 0; start < matching.length; start += 450) {
        final batch = _db.batch();
        for (final doc in matching.skip(start).take(450)) {
          batch.delete(doc.reference);
        }
        await batch.commit();
      }
      return;
    }

    await _events.doc(id).delete();
  }

  Future<void> markAllAsRead() async {
    await _ensureAdminSignedIn();
    final snapshot = await _events.get();
    await _markDocumentsRead(
      snapshot.docs.where((doc) => doc.data()['isRead'] != true),
    );
  }

  Future<void> _markDocumentsRead(
    Iterable<QueryDocumentSnapshot<Map<String, dynamic>>> documents,
  ) async {
    final docs = documents.toList();
    for (var start = 0; start < docs.length; start += 450) {
      final batch = _db.batch();
      for (final doc in docs.skip(start).take(450)) {
        batch.update(doc.reference, {
          'isRead': true,
          'readAt': FieldValue.serverTimestamp(),
        });
      }
      await batch.commit();
    }
  }
}
