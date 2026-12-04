import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class UserNotification {
  const UserNotification({
    required this.id,
    required this.title,
    required this.body,
    required this.type,
    required this.isRead,
    required this.createdAt,
    this.relatedId,
    this.status,
  });

  final String id;
  final String title;
  final String body;
  final String type;
  final bool isRead;
  final DateTime? createdAt;
  final String? relatedId;
  final String? status;

  factory UserNotification.fromDoc(
    QueryDocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data();
    final rawDate = data['createdAt'];
    return UserNotification(
      id: doc.id,
      title: data['title'] as String? ?? 'Notification',
      body: data['body'] as String? ?? data['message'] as String? ?? '',
      type: data['type'] as String? ?? 'general',
      isRead: data['isRead'] == true,
      createdAt: rawDate is Timestamp ? rawDate.toDate() : null,
      relatedId: data['relatedId'] as String?,
      status: data['status'] as String?,
    );
  }
}

class UserNotificationsService {
  UserNotificationsService({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  })  : _db = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _db;
  final FirebaseAuth _auth;

  String get _uid {
    final uid = _auth.currentUser?.uid;
    if (uid == null || uid.isEmpty) {
      throw StateError('Please sign in to view notifications.');
    }
    return uid;
  }

  CollectionReference<Map<String, dynamic>> get _notifications =>
      _db.collection('users').doc(_uid).collection('notifications');

  Stream<List<UserNotification>> watchNotifications() => _notifications
      .orderBy('createdAt', descending: true)
      .snapshots()
      .map((snapshot) => snapshot.docs.map(UserNotification.fromDoc).toList());

  Stream<int> watchUnreadCount() => _notifications
      .where('isRead', isEqualTo: false)
      .snapshots()
      .map((snapshot) => snapshot.size);

  Future<void> markRead(String id) =>
      _notifications.doc(id).update({
        'isRead': true,
        'readAt': FieldValue.serverTimestamp(),
      });

  Future<void> deleteNotification(String id) async {
    if (id.isEmpty) return;
    await _notifications.doc(id).delete();
  }

  Future<void> markAllRead() async {
    final snapshot = await _notifications.where('isRead', isEqualTo: false).get();
    final batch = _db.batch();
    for (final doc in snapshot.docs) {
      batch.update(doc.reference, {
        'isRead': true,
        'readAt': FieldValue.serverTimestamp(),
      });
    }
    if (snapshot.docs.isNotEmpty) await batch.commit();
  }

  static Future<void> addForCurrentUser({
    required String title,
    required String body,
    required String type,
    String? relatedId,
    String? status,
  }) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .collection('notifications')
          .add({
        'title': title,
        'body': body,
        'type': type,
        'relatedId': relatedId,
        'status': status,
        'isRead': false,
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (_) {
      // Notification failures must not undo the learning action itself.
    }
  }
}
