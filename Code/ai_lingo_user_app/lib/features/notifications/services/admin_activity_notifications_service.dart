import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

/// Sends learner activity events to every admin document in `admin`.
/// Admin notifications are stored beside announcements at:
/// `admin/{adminDocumentId}/notifications/{notificationId}`.
class AdminActivityNotificationsService {
  AdminActivityNotificationsService({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  })  : _db = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _db;
  final FirebaseAuth _auth;

  Future<Map<String, String>> _learnerDetails(User user) async {
    final snapshot = await _db.collection('users').doc(user.uid).get();
    final data = snapshot.data() ?? <String, dynamic>{};
    final storedName = (data['name'] as String?)?.trim() ?? '';
    final name = storedName.isNotEmpty
        ? storedName
        : ((user.displayName?.trim().isNotEmpty ?? false)
            ? user.displayName!.trim()
            : 'Learner');
    return {
      'name': name,
      'email': (data['email'] as String?) ?? user.email ?? '',
    };
  }

  // This is the admin document ID shown in the Firebase screenshot supplied
  // with the project. Using it avoids exposing the admin collection to learners.
  static const String _adminDocumentId = 'TeucDxrsotQYp2UljMFUO0Az7Ov2';

  /// Learner apps write a validated event to a staging collection.
  /// A trusted Cloud Function copies it into admin/{adminUid}/notifications.
  Future<void> _writeToAdmins({
    required String notificationId,
    required String title,
    required String category,
    required String description,
    required String icon,
    required String eventType,
    required String learnerName,
    required String learnerEmail,
    required String learnerUid,
    required String relatedId,
    String? practiceDate,
  }) async {
    await _db.collection('adminNotificationEvents').doc(notificationId).set({
      'type': eventType,
      'userId': learnerUid,
      'userName': learnerName,
      'userEmail': learnerEmail,
      'relatedId': relatedId,
      'title': title,
      'category': category,
      'description': description,
      'icon': icon,
      'createdAt': FieldValue.serverTimestamp(),
      if (practiceDate != null) 'practiceDate': practiceDate,
    }, SetOptions(merge: false));
  }

  /// A single notification per complaint, safe to retry with the same ID.
  Future<void> recordNewComplaint({
    required String complaintId,
    required String title,
    required String category,
  }) async {
    try {
      final user = _auth.currentUser;
      if (user == null) return;
      final learner = await _learnerDetails(user);
      await _writeToAdmins(
        notificationId: 'complaint_$complaintId',
        title: 'New complaint from ${learner['name']}',
        category: '#${complaintId.substring(0, complaintId.length < 8 ? complaintId.length : 8)} · $category',
        description: title,
        icon: 'message-square-warning.svg',
        eventType: 'complaint',
        learnerName: learner['name']!,
        learnerEmail: learner['email']!,
        learnerUid: user.uid,
        relatedId: complaintId,
      );
    } catch (_) {
      // Activity notification failures must not block complaint submission.
    }
  }

  /// Stores one idempotent daily Practice-open event per learner.
  /// The admin app groups these records to display the distinct-student count.
  Future<void> recordPracticeOpened({required String sessionId}) async {
    try {
      final user = _auth.currentUser;
      if (user == null) return;
      final learner = await _learnerDetails(user);
      final now = DateTime.now();
      final dayKey = '${now.year.toString().padLeft(4, '0')}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}';
      await _writeToAdmins(
        notificationId: 'practice_open_${user.uid}_$dayKey',
        title: '${learner['name']} opened Practice',
        category: 'Practice · Daily activity',
        description: '${learner['name']} opened a Practice quiz today.',
        icon: 'users-round.svg',
        eventType: 'practice_open',
        learnerName: learner['name']!,
        learnerEmail: learner['email']!,
        learnerUid: user.uid,
        relatedId: sessionId,
        practiceDate: dayKey,
      );
    } catch (_) {
      // Practice remains usable if the admin notification write is unavailable.
    }
  }

  /// One AI-chat notification per practice session (not per message).
  Future<void> recordAiChatStarted({
    required String sessionId,
    required String scenarioName,
  }) async {
    try {
      final user = _auth.currentUser;
      if (user == null) return;
      final learner = await _learnerDetails(user);
      await _writeToAdmins(
        notificationId: 'ai_chat_$sessionId',
        title: '${learner['name']} started an AI conversation',
        category: 'Practice · AI conversation',
        description: '${learner['name']} opened Practice and started chatting with AI in "$scenarioName".',
        icon: 'messages-square.svg',
        eventType: 'ai_chat',
        learnerName: learner['name']!,
        learnerEmail: learner['email']!,
        learnerUid: user.uid,
        relatedId: sessionId,
      );
    } catch (_) {
      // AI conversation must not fail because an admin notification could not be saved.
    }
  }
}
