import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/complaint_models.dart';
import 'complaints_service.dart';

class FirestoreComplaintsService implements ComplaintsService {
  FirestoreComplaintsService({FirebaseFirestore? firestore, FirebaseAuth? auth})
      : _db = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _db;
  final FirebaseAuth _auth;
  CollectionReference<Map<String, dynamic>> get _collection =>
      _db.collection('complaints');

  Stream<void> watchChanges() =>
    _collection.snapshots().skip(1).map((_) {});

  @override
  Future<List<String>> fetchCategories() async {
    final snapshot = await _collection.get();
    return snapshot.docs
        .map((doc) => (doc.data()['category'] as String?) ?? '')
        .where((value) => value.isNotEmpty)
        .toSet()
        .toList()
      ..sort();
  }

  @override
  Future<ComplaintsPage> fetchComplaints(ComplaintsQuery query) async {
    final snapshot = await _collection.orderBy('createdAt', descending: true).get();
    final all = snapshot.docs.map(_fromDocument).toList();
    var filtered = List<ComplaintItem>.from(all);

    switch (query.statusTab) {
      case ComplaintStatusTab.all:
        break;
      case ComplaintStatusTab.pending:
        filtered = filtered.where((item) => item.status == ComplaintStatus.pending).toList();
        break;
      case ComplaintStatusTab.resolved:
        filtered = filtered.where((item) => item.status == ComplaintStatus.resolved).toList();
        break;
    }
    if (query.category != null && query.category!.isNotEmpty) {
      filtered = filtered.where((item) => item.category == query.category).toList();
    }
    final search = query.searchQuery.trim().toLowerCase();
    if (search.isNotEmpty) {
      filtered = filtered.where((item) =>
        item.learnerName.toLowerCase().contains(search) ||
        item.title.toLowerCase().contains(search) ||
        item.id.toLowerCase().contains(search) ||
        item.description.toLowerCase().contains(search) ||
        item.learnerEmail.toLowerCase().contains(search)).toList();
    }
    filtered.sort((a,b) => query.sort == ComplaintSort.newestFirst
        ? b.submittedAt.compareTo(a.submittedAt)
        : a.submittedAt.compareTo(b.submittedAt));
    final start = query.offset.clamp(0, filtered.length);
    final end = (query.offset + query.limit).clamp(0, filtered.length);
    return ComplaintsPage(
      items: filtered.sublist(start,end),
      filteredTotal: filtered.length,
      allCount: all.length,
      pendingCount: all.where((e) => e.status == ComplaintStatus.pending).length,
      resolvedCount: all.where((e) => e.status == ComplaintStatus.resolved).length,
      hasMore: end < filtered.length,
    );
  }

  @override
  Future<ComplaintItem> fetchComplaintById(String id) async {
    final doc = await _collection.doc(id).get();
    if (!doc.exists) throw StateError('Complaint $id was not found.');
    return _fromMap(doc.id, doc.data()!);
  }

  @override
  Future<void> updateStatus(String complaintId, ComplaintStatus status) async {
    final user = _auth.currentUser;
    if (user == null) throw StateError('Admin is not signed in.');
    final complaintRef = _collection.doc(complaintId);
    final before = await complaintRef.get();
    final previous = before.data() ?? <String, dynamic>{};
    final data = <String, dynamic>{
      'status': status.name,
      'updatedAt': FieldValue.serverTimestamp(),
      'adminUid': user.uid,
    };
    if (status == ComplaintStatus.inProgress) {
      data['startedAt'] = FieldValue.serverTimestamp();
    }
    if (status == ComplaintStatus.resolved) {
      data['resolvedAt'] = FieldValue.serverTimestamp();
    }
    await complaintRef.update(data);
    if (status == ComplaintStatus.inProgress &&
        previous['status'] != ComplaintStatus.inProgress.name) {
      await _notifyLearner(
        previous,
        title: 'Your complaint was viewed',
        body: 'The admin has viewed your complaint "${previous['title'] ?? 'Complaint'}" and is reviewing it.',
        type: 'complaint_status',
        complaintId: complaintId,
        status: status.name,
      );
    } else if (status == ComplaintStatus.resolved &&
        previous['status'] != ComplaintStatus.resolved.name) {
      await _notifyLearner(
        previous,
        title: 'Complaint status updated',
        body: 'Your complaint "${previous['title'] ?? 'Complaint'}" is now Resolved.',
        type: 'complaint_status',
        complaintId: complaintId,
        status: status.name,
      );
    }
  }

  @override
  Future<ComplaintItem> submitReply(ComplaintReplyRequest request) async {
    final user = _auth.currentUser;
    if (user == null) throw StateError('Admin is not signed in.');
    final reply = request.reply.trim();
    if (reply.isEmpty) throw ArgumentError('Reply cannot be empty.');
    final data = <String, dynamic>{
      'adminReply': reply,
      'repliedAt': FieldValue.serverTimestamp(),
      'status': request.status.name,
      'updatedAt': FieldValue.serverTimestamp(),
      'adminUid': user.uid,
    };
    if (request.status == ComplaintStatus.inProgress) {
      data['startedAt'] = FieldValue.serverTimestamp();
    }
    if (request.status == ComplaintStatus.resolved) {
      data['resolvedAt'] = FieldValue.serverTimestamp();
    }
    final complaintRef = _collection.doc(request.complaintId);
    final before = await complaintRef.get();
    final previous = before.data() ?? <String, dynamic>{};
    await complaintRef.update(data);
    await _notifyLearner(
      previous,
      title: 'Admin replied to your complaint',
      body: 'The admin replied to "${previous['title'] ?? 'your complaint'}". Status: ${request.status.name}.',
      type: 'complaint_reply',
      complaintId: request.complaintId,
      status: request.status.name,
    );
    return fetchComplaintById(request.complaintId);
  }

  Future<void> _notifyLearner(
    Map<String, dynamic> complaint, {
    required String title,
    required String body,
    required String type,
    required String complaintId,
    required String status,
  }) async {
    final uid = (complaint['userId'] ?? '').toString().trim();
    if (uid.isEmpty) return;
    try {
      await _db.collection('users').doc(uid).collection('notifications').add({
        'title': title,
        'body': body,
        'type': type,
        'relatedId': complaintId,
        'status': status,
        'isRead': false,
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (_) {
      // Keep complaint workflow successful if notification rules are not yet configured.
    }
  }

  ComplaintItem _fromDocument(QueryDocumentSnapshot<Map<String,dynamic>> doc) =>
      _fromMap(doc.id, doc.data());

  ComplaintItem _fromMap(String id, Map<String,dynamic> data) {
    final timestamp = data['createdAt'];
    final date = timestamp is Timestamp ? timestamp.toDate() : DateTime.now();
    final name = (data['learnerName'] as String?) ?? (data['userName'] as String?) ?? 'Learner';
    final category = (data['category'] as String?) ?? 'Other';
    final message = (data['message'] as String?) ?? (data['description'] as String?) ?? '';
    return ComplaintItem(
      id: id,
      learnerName: name,
      learnerEmail: (data['learnerEmail'] as String?) ?? (data['userEmail'] as String?) ?? '',
      initials: _initials(name),
      title: (data['title'] as String?) ?? 'Complaint',
      description: message,
      message: message,
      status: ComplaintStatus.values.firstWhere(
        (value) => value.name == data['status'],
        orElse: () => ComplaintStatus.pending,
      ),
      category: category,
      categoryLabel: (data['categoryLabel'] as String?) ?? category,
      submittedAt: date,
      adminReply: data['adminReply'] as String?,
    );
  }

  String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return 'U';
    return parts.take(2).map((p) => p[0].toUpperCase()).join();
  }
}
