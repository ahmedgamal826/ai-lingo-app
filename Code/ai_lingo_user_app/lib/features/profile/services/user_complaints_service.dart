import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../notifications/services/user_notifications_service.dart';
import '../../notifications/services/admin_activity_notifications_service.dart';

class UserComplaint {
  const UserComplaint({required this.id, required this.title, required this.category,
    required this.description, required this.status, required this.createdAt,
    this.adminReply});
  final String id, title, category, description, status;
  final DateTime? createdAt;
  final String? adminReply;

  factory UserComplaint.fromDoc(DocumentSnapshot<Map<String,dynamic>> doc) {
    final data = doc.data() ?? {};
    final created = data['createdAt'];
    return UserComplaint(
      id: doc.id,
      title: data['title'] as String? ?? '',
      category: data['category'] as String? ?? 'Other',
      description: data['description'] as String? ?? data['message'] as String? ?? '',
      status: data['status'] as String? ?? 'pending',
      createdAt: created is Timestamp ? created.toDate() : null,
      adminReply: data['adminReply'] as String?,
    );
  }
}

class UserComplaintsService {
  UserComplaintsService({FirebaseFirestore? firestore, FirebaseAuth? auth})
      : _db = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;
  final FirebaseFirestore _db;
  final FirebaseAuth _auth;

  CollectionReference<Map<String,dynamic>> get _complaints => _db.collection('complaints');

  String get _uid {
    final user = _auth.currentUser;
    if (user == null) throw StateError('Please sign in again to submit or view complaints.');
    return user.uid;
  }

  Stream<List<UserComplaint>> watchMine() => _complaints
      .where('userId', isEqualTo: _uid)
      .snapshots()
      .map((snapshot) {
        final items = snapshot.docs.map(UserComplaint.fromDoc).toList();
        items.sort((a,b) => (b.createdAt ?? DateTime(2000)).compareTo(a.createdAt ?? DateTime(2000)));
        return items;
      });

  Stream<UserComplaint?> watchById(String id) => _complaints.doc(id).snapshots()
      .map((doc) => doc.exists ? UserComplaint.fromDoc(doc) : null);

  Future<String> submit({required String title, required String category, required String description}) async {
    final user = _auth.currentUser;
    if (user == null) throw StateError('Please sign in again to submit a complaint.');
    final userDoc = await _db.collection('users').doc(user.uid).get();
    final userData = userDoc.data() ?? {};
    final name = (userData['name'] as String?)?.trim().isNotEmpty == true
        ? (userData['name'] as String).trim()
        : (user.displayName ?? 'Learner');
    final email = (userData['email'] as String?) ?? user.email ?? '';
    final ref = _complaints.doc();
    await ref.set({
      'userId': user.uid,
      'learnerName': name,
      'learnerEmail': email,
      'userName': name,
      'userEmail': email,
      'title': title.trim(),
      'category': category,
      'categoryLabel': category,
      'description': description.trim(),
      'message': description.trim(),
      'status': 'pending',
      'adminReply': null,
      'adminUid': null,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
      'startedAt': null,
      'resolvedAt': null,
      'repliedAt': null,
    });
    await AdminActivityNotificationsService().recordNewComplaint(
      complaintId: ref.id,
      title: title.trim(),
      category: category,
    );
    await UserNotificationsService.addForCurrentUser(
      title: 'Complaint submitted',
      body: 'Your complaint "${title.trim()}" was submitted. Current status: Pending.',
      type: 'complaint',
      relatedId: ref.id,
      status: 'pending',
    );
    return ref.id;
  }
}
