import 'package:cloud_firestore/cloud_firestore.dart';

import '../../notifications/services/user_notifications_service.dart';
import '../../notifications/services/admin_activity_notifications_service.dart';

import '../../../core/services/firestore_service.dart';
import '../models/conversation_models.dart';
import '../models/practise_session_models.dart';
import '../models/scenario_models.dart';
import 'practise_activity_metrics.dart';

/// No-op persistence used when the user is signed out or in unit tests.
class NoOpPractiseSessionService implements PractiseSessionService {
  const NoOpPractiseSessionService();

  @override
  Future<PractiseSessionRecord> createSession({
    required String sessionId,
    required ScenarioItem scenario,
    required String levelLabel,
    required String levelCode,
    String? previousSessionId,
  }) async {
    final now = DateTime.now();
    return PractiseSessionRecord(
      sessionId: sessionId,
      scenarioId: FirestorePractiseSessionService.scenarioIdFor(scenario),
      scenarioName: scenario.title,
      levelLabel: levelLabel,
      levelCode: levelCode,
      status: PractiseSessionStatus.inProgress,
      startedAt: now,
      createdAt: now,
      updatedAt: now,
      messageCount: 0,
      previousSessionId: previousSessionId,
    );
  }

  @override
  Future<void> saveMessage({
    required String sessionId,
    required ConversationMessage message,
  }) async {}

  @override
  Future<void> touchSession({
    required String sessionId,
    bool? usingMockFallback,
  }) async {}

  @override
  Future<void> reopenSession({required String sessionId}) async {}

  @override
  Future<void> completeSession({
    required String sessionId,
    required ConversationEvaluation evaluation,
  }) async {}

  @override
  Future<PractiseSessionRecord?> getSession(String sessionId) async => null;

  @override
  Future<List<ConversationMessage>> getMessages(String sessionId) async =>
      const [];

  @override
  Future<PractiseSessionRecord?> findLatestInProgress({
    required String scenarioId,
  }) async =>
      null;

  @override
  Future<PractiseStatsSnapshot> loadStats() async =>
      const PractiseStatsSnapshot(
        completedSessions: 0,
        averageScorePercent: 0,
        inProgressSessions: 0,
        scoredEvaluations: 0,
        minutesToday: 0,
        streakDays: 0,
      );
}

/// Persistence API for practice sessions under `users/{uid}/practise`.
///
/// Implementations must use stable document IDs so retries are idempotent.
abstract class PractiseSessionService {
  Future<PractiseSessionRecord> createSession({
    required String sessionId,
    required ScenarioItem scenario,
    required String levelLabel,
    required String levelCode,
    String? previousSessionId,
  });

  Future<void> saveMessage({
    required String sessionId,
    required ConversationMessage message,
  });

  Future<void> touchSession({
    required String sessionId,
    bool? usingMockFallback,
  });

  /// Marks a completed session as in-progress again without wiping evaluation.
  Future<void> reopenSession({required String sessionId});

  Future<void> completeSession({
    required String sessionId,
    required ConversationEvaluation evaluation,
  });

  Future<PractiseSessionRecord?> getSession(String sessionId);

  Future<List<ConversationMessage>> getMessages(String sessionId);

  Future<PractiseSessionRecord?> findLatestInProgress({
    required String scenarioId,
  });

  Future<PractiseStatsSnapshot> loadStats();
}

/// Firestore-backed practice persistence.
class FirestorePractiseSessionService implements PractiseSessionService {
  FirestorePractiseSessionService({FirestoreService? firestoreService})
      : _db = firestoreService ?? FirestoreService.instance;

  final FirestoreService _db;

  CollectionReference<Map<String, dynamic>> get _sessions =>
      _db.practiseCollection();

  CollectionReference<Map<String, dynamic>> _messages(String sessionId) =>
      _sessions.doc(sessionId).collection('messages');

  @override
  Future<PractiseSessionRecord> createSession({
    required String sessionId,
    required ScenarioItem scenario,
    required String levelLabel,
    required String levelCode,
    String? previousSessionId,
  }) async {
    final now = DateTime.now();
    final record = PractiseSessionRecord(
      sessionId: sessionId,
      scenarioId: _scenarioId(scenario),
      scenarioName: scenario.title,
      levelLabel: levelLabel,
      levelCode: levelCode,
      status: PractiseSessionStatus.inProgress,
      startedAt: now,
      createdAt: now,
      updatedAt: now,
      messageCount: 0,
      previousSessionId: previousSessionId,
    );

    await _db.guardAction(() async {
      final ref = _sessions.doc(sessionId);
      final existing = await ref.get();
      if (existing.exists) {
        // Keep the original session document, but still record today's open.
        await AdminActivityNotificationsService().recordPracticeOpened(
          sessionId: sessionId,
        );
        return;
      }
      await ref.set(record.toMap(useServerTimestamps: true));
      await AdminActivityNotificationsService().recordPracticeOpened(
        sessionId: sessionId,
      );
      await UserNotificationsService.addForCurrentUser(
        title: 'Practice started',
        body: 'You opened "${scenario.title}". Continue and complete this practice.',
        type: 'practice',
        relatedId: sessionId,
        status: PractiseSessionStatus.inProgress,
      );
    });

    return record;
  }

  @override
  Future<void> saveMessage({
    required String sessionId,
    required ConversationMessage message,
  }) async {
    final record = PractiseMessageRecord(
      messageId: message.id,
      text: message.text,
      sender: message.isUser ? 'user' : 'ai',
      createdAt: message.createdAt,
      source: message.isUser ? null : message.source,
    );

    await _db.guardAction(() async {
      final msgRef = _messages(sessionId).doc(message.id);
      final existing = await msgRef.get();
      await msgRef.set(record.toMap(), SetOptions(merge: true));

      await _sessions.doc(sessionId).set(
        {
          'updatedAt': FieldValue.serverTimestamp(),
          'lastMessageAt': Timestamp.fromDate(message.createdAt),
          if (!existing.exists) 'messageCount': FieldValue.increment(1),
          'status': PractiseSessionStatus.inProgress,
        },
        SetOptions(merge: true),
      );
      // Notify the admin and learner once, when the first AI reply is persisted.
      if (!message.isUser) {
        final sessionRef = _sessions.doc(sessionId);
        final sessionSnapshot = await sessionRef.get();
        final sessionData = sessionSnapshot.data() ?? <String, dynamic>{};
        final scenarioName =
            (sessionData['scenarioName'] as String?) ?? 'Practice';
        final updates = <String, dynamic>{};

        if (sessionData['adminAiChatNotified'] != true) {
          await AdminActivityNotificationsService().recordAiChatStarted(
            sessionId: sessionId,
            scenarioName: scenarioName,
          );
          updates['adminAiChatNotified'] = true;
        }

        if (sessionData['userAiChatNotified'] != true) {
          await UserNotificationsService.addForCurrentUser(
            title: 'AI practice started',
            body: 'You started an AI chat in "$scenarioName". Continue the conversation and complete your practice.',
            type: 'ai_chat',
            relatedId: sessionId,
            status: PractiseSessionStatus.inProgress,
          );
          updates['userAiChatNotified'] = true;
        }

        if (updates.isNotEmpty) {
          await sessionRef.set(updates, SetOptions(merge: true));
        }
      }
    });
  }

  @override
  Future<void> touchSession({
    required String sessionId,
    bool? usingMockFallback,
  }) async {
    await _db.guardAction(() async {
      await _sessions.doc(sessionId).set(
        {
          'updatedAt': FieldValue.serverTimestamp(),
          'usingMockFallback': ?usingMockFallback,
        },
        SetOptions(merge: true),
      );
    });
  }

  @override
  Future<void> reopenSession({required String sessionId}) async {
    await _db.guardAction(() async {
      final ref = _sessions.doc(sessionId);
      final snapshot = await ref.get();
      final name = snapshot.data()?['scenarioName']?.toString() ?? 'Practice';
      await ref.set(
        {
          'status': PractiseSessionStatus.inProgress,
          'updatedAt': FieldValue.serverTimestamp(),
          // Keep evaluation map intact for history / reopening scores.
        },
        SetOptions(merge: true),
      );
      await UserNotificationsService.addForCurrentUser(
        title: 'Practice opened',
        body: 'You opened "$name". Continue and complete this practice.',
        type: 'practice',
        relatedId: sessionId,
        status: PractiseSessionStatus.inProgress,
      );
    });
  }

  @override
  Future<void> completeSession({
    required String sessionId,
    required ConversationEvaluation evaluation,
  }) async {
    final payload = evaluationToMap(evaluation);
    await _db.guardAction(() async {
      await _sessions.doc(sessionId).set(
        {
          'status': PractiseSessionStatus.completed,
          'completedAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
          'evaluation': payload,
        },
        SetOptions(merge: true),
      );
    });
  }

  @override
  Future<PractiseSessionRecord?> getSession(String sessionId) async {
    return _db.guardAction(() async {
      final snap = await _sessions.doc(sessionId).get();
      if (!snap.exists) return null;
      return PractiseSessionRecord.fromDoc(snap);
    });
  }

  @override
  Future<List<ConversationMessage>> getMessages(String sessionId) async {
    return _db.guardAction(() async {
      final snap = await _messages(sessionId)
          .orderBy('createdAt')
          .get();
      final messages = snap.docs
          .map((doc) => PractiseMessageRecord.fromDoc(doc).toConversationMessage())
          .toList();
      // Stable fallback sort if timestamps collide.
      messages.sort((a, b) => a.createdAt.compareTo(b.createdAt));
      return messages;
    });
  }

  @override
  Future<PractiseSessionRecord?> findLatestInProgress({
    required String scenarioId,
  }) async {
    return _db.guardAction(() async {
      final snap = await _sessions
          .where('status', isEqualTo: PractiseSessionStatus.inProgress)
          .where('scenarioId', isEqualTo: scenarioId)
          .orderBy('updatedAt', descending: true)
          .limit(1)
          .get();
      if (snap.docs.isEmpty) return null;
      return PractiseSessionRecord.fromDoc(snap.docs.first);
    });
  }

  @override
  Future<PractiseStatsSnapshot> loadStats() async {
    return _db.guardAction(() async {
      final snap = await _sessions.get();
      final records = <PractiseSessionRecord>[];
      for (final doc in snap.docs) {
        try {
          records.add(PractiseSessionRecord.fromDoc(doc));
        } catch (_) {
          // Skip malformed practise docs so one bad record cannot blank Home.
        }
      }
      return PractiseActivityMetrics.aggregate(records);
    });
  }

  static String scenarioIdFor(ScenarioItem scenario) => _scenarioId(scenario);

  static String _scenarioId(ScenarioItem scenario) {
    return scenario.title.trim().toLowerCase().replaceAll(RegExp(r'\s+'), '_');
  }

  static Map<String, dynamic> evaluationToMap(ConversationEvaluation evaluation) {
    return {
      'overallScore': evaluation.overallScore,
      'overallSummary': evaluation.overallSummary,
      'grammarScore': evaluation.scoreFor('Grammar'),
      'vocabularyScore': evaluation.scoreFor('Vocabulary'),
      'conversationScore': evaluation.scoreFor('Conversation'),
      'hasSufficientEvidence': evaluation.hasSufficientEvidence,
      'evaluationStatus': evaluation.status.name,
      'levelCode': evaluation.levelCode,
      'categoryScores': evaluation.categoryScores
          .map((c) => {'label': c.label, 'score': c.score})
          .toList(),
      'corrections': evaluation.corrections
          .map(
            (c) => {
              'badgeLabel': c.badgeLabel,
              'originalText': c.originalText,
              'correctedText': c.correctedText,
              'explanation': c.explanation,
              'kind': c.kind.name,
              'ruleId': c.ruleId,
              if (c.sourceMessageId != null)
                'sourceMessageId': c.sourceMessageId,
            },
          )
          .toList(),
      'coachFeedback': evaluation.coachFeedback,
      'nextSuggestions': evaluation.suggestedPhrases,
      if (evaluation.strengthsSummary != null)
        'strengthsSummary': evaluation.strengthsSummary,
      'isMockEvaluation': evaluation.isMockEvaluation,
      'levelLabel': evaluation.levelLabel,
      'categoryLabel': evaluation.categoryLabel,
      if (evaluation.analyzedMessageIds.isNotEmpty)
        'analyzedMessageIds': evaluation.analyzedMessageIds,
      'evaluatedAt': FieldValue.serverTimestamp(),
    };
  }

  /// Rebuilds an evaluation model from a persisted practise session map.
  static ConversationEvaluation evaluationFromMap({
    required Map<String, dynamic> data,
    required ScenarioItem scenario,
  }) {
    final correctionsRaw = data['corrections'];
    final corrections = <GrammarCorrection>[];
    if (correctionsRaw is List) {
      for (final item in correctionsRaw) {
        if (item is! Map) continue;
        final map = Map<String, dynamic>.from(item);
        corrections.add(
          GrammarCorrection(
            badgeLabel: (map['badgeLabel'] as String?) ?? 'NOTE',
            originalText: (map['originalText'] as String?) ?? '',
            correctedText: (map['correctedText'] as String?) ?? '',
            explanation: (map['explanation'] as String?) ?? '',
            kind: _findingKind(map['kind'] as String?),
            ruleId: map['ruleId'] as String?,
            sourceMessageId: map['sourceMessageId'] as String?,
          ),
        );
      }
    }

    List<CategoryScore> categories = [];
    final categoriesRaw = data['categoryScores'];
    if (categoriesRaw is List && categoriesRaw.isNotEmpty) {
      for (final item in categoriesRaw) {
        if (item is! Map) continue;
        final map = Map<String, dynamic>.from(item);
        categories.add(
          CategoryScore(
            label: (map['label'] as String?) ?? '',
            score: (map['score'] as num?)?.toInt(),
          ),
        );
      }
    } else {
      categories = [
        CategoryScore(
          label: 'Grammar',
          score: (data['grammarScore'] as num?)?.toInt(),
        ),
        CategoryScore(
          label: 'Vocabulary',
          score: (data['vocabularyScore'] as num?)?.toInt(),
        ),
        CategoryScore(
          label: 'Conversation',
          score: (data['conversationScore'] as num?)?.toInt(),
        ),
      ];
    }

    final suggestionsRaw = data['nextSuggestions'] ?? data['suggestedPhrases'];
    final suggestions = suggestionsRaw is List
        ? suggestionsRaw.map((e) => e.toString()).toList()
        : <String>[];

    final availableCount = categories.where((c) => c.isAvailable).length;
    final status = _evaluationStatus(
      raw: data['evaluationStatus'] as String?,
      availableCount: availableCount,
      legacyHasEvidence: data['hasSufficientEvidence'] == true ||
          data['overallScore'] != null,
    );

    final analyzedRaw = data['analyzedMessageIds'];
    final analyzedMessageIds = analyzedRaw is List
        ? analyzedRaw.map((e) => e.toString()).toList()
        : const <String>[];

    return ConversationEvaluation(
      overallScore: (data['overallScore'] as num?)?.toInt(),
      overallSummary: (data['overallSummary'] as String?) ?? '',
      categoryScores: categories,
      corrections: corrections,
      coachFeedback: (data['coachFeedback'] as String?) ?? '',
      suggestedPhrases: suggestions,
      isMockEvaluation: data['isMockEvaluation'] != false,
      scenario: scenario,
      levelLabel: (data['levelLabel'] as String?) ?? '',
      categoryLabel: (data['categoryLabel'] as String?) ?? '',
      levelCode: data['levelCode'] as String?,
      hasSufficientEvidence: status != EvaluationStatus.insufficientData,
      status: status,
      strengthsSummary: data['strengthsSummary'] as String?,
      analyzedMessageIds: analyzedMessageIds,
    );
  }

  static EvaluationStatus _evaluationStatus({
    required String? raw,
    required int availableCount,
    required bool legacyHasEvidence,
  }) {
    switch (raw) {
      case 'evaluated':
        return EvaluationStatus.evaluated;
      case 'partial':
        return EvaluationStatus.partial;
      case 'insufficientData':
      case 'insufficient_data':
        return EvaluationStatus.insufficientData;
    }
    if (availableCount >= 3) return EvaluationStatus.evaluated;
    if (availableCount >= 1) return EvaluationStatus.partial;
    if (legacyHasEvidence) return EvaluationStatus.partial;
    return EvaluationStatus.insufficientData;
  }

  static EvaluationFindingKind _findingKind(String? raw) {
    switch (raw) {
      case 'vocabulary':
        return EvaluationFindingKind.vocabulary;
      case 'style':
        return EvaluationFindingKind.style;
      case 'spelling':
        return EvaluationFindingKind.spelling;
      case 'grammar':
      default:
        return EvaluationFindingKind.grammar;
    }
  }
}

/// In-memory fake for unit tests (no Firebase).
class FakePractiseSessionService implements PractiseSessionService {
  final Map<String, PractiseSessionRecord> sessions = {};
  final Map<String, List<ConversationMessage>> messages = {};
  final List<String> savedMessageIds = [];
  int createCalls = 0;
  bool failNextWrite = false;
  bool failNextComplete = false;
  bool failNextGetMessages = false;
  bool failNextFindLatest = false;

  @override
  Future<PractiseSessionRecord> createSession({
    required String sessionId,
    required ScenarioItem scenario,
    required String levelLabel,
    required String levelCode,
    String? previousSessionId,
  }) async {
    createCalls += 1;
    if (failNextWrite) {
      failNextWrite = false;
      throw const FirestoreServiceException(
        'Simulated write failure',
        code: 'unavailable',
      );
    }
    final existing = sessions[sessionId];
    if (existing != null) return existing;
    final now = DateTime.now();
    final record = PractiseSessionRecord(
      sessionId: sessionId,
      scenarioId: FirestorePractiseSessionService.scenarioIdFor(scenario),
      scenarioName: scenario.title,
      levelLabel: levelLabel,
      levelCode: levelCode,
      status: PractiseSessionStatus.inProgress,
      startedAt: now,
      createdAt: now,
      updatedAt: now,
      messageCount: 0,
      previousSessionId: previousSessionId,
    );
    sessions[sessionId] = record;
    messages.putIfAbsent(sessionId, () => []);
    return record;
  }

  @override
  Future<void> saveMessage({
    required String sessionId,
    required ConversationMessage message,
  }) async {
    if (failNextWrite) {
      failNextWrite = false;
      throw const FirestoreServiceException(
        'Simulated write failure',
        code: 'unavailable',
      );
    }
    final list = messages.putIfAbsent(sessionId, () => []);
    final index = list.indexWhere((m) => m.id == message.id);
    if (index >= 0) {
      list[index] = message;
    } else {
      list.add(message);
      savedMessageIds.add(message.id);
      final current = sessions[sessionId];
      if (current != null) {
        sessions[sessionId] = PractiseSessionRecord(
          sessionId: current.sessionId,
          scenarioId: current.scenarioId,
          scenarioName: current.scenarioName,
          levelLabel: current.levelLabel,
          levelCode: current.levelCode,
          status: PractiseSessionStatus.inProgress,
          startedAt: current.startedAt,
          createdAt: current.createdAt,
          updatedAt: DateTime.now(),
          messageCount: current.messageCount + 1,
          lastMessageAt: message.createdAt,
          completedAt: current.completedAt,
          usingMockFallback: current.usingMockFallback,
          previousSessionId: current.previousSessionId,
          evaluation: current.evaluation,
        );
      }
    }
  }

  @override
  Future<void> touchSession({
    required String sessionId,
    bool? usingMockFallback,
  }) async {
    final current = sessions[sessionId];
    if (current == null) return;
    sessions[sessionId] = PractiseSessionRecord(
      sessionId: current.sessionId,
      scenarioId: current.scenarioId,
      scenarioName: current.scenarioName,
      levelLabel: current.levelLabel,
      levelCode: current.levelCode,
      status: current.status,
      startedAt: current.startedAt,
      createdAt: current.createdAt,
      updatedAt: DateTime.now(),
      messageCount: current.messageCount,
      lastMessageAt: current.lastMessageAt,
      completedAt: current.completedAt,
      usingMockFallback: usingMockFallback ?? current.usingMockFallback,
      previousSessionId: current.previousSessionId,
      evaluation: current.evaluation,
    );
  }

  @override
  Future<void> reopenSession({required String sessionId}) async {
    final current = sessions[sessionId];
    if (current == null) {
      throw const FirestoreServiceException(
        'Session not found',
        code: 'not-found',
      );
    }
    sessions[sessionId] = PractiseSessionRecord(
      sessionId: current.sessionId,
      scenarioId: current.scenarioId,
      scenarioName: current.scenarioName,
      levelLabel: current.levelLabel,
      levelCode: current.levelCode,
      status: PractiseSessionStatus.inProgress,
      startedAt: current.startedAt,
      createdAt: current.createdAt,
      updatedAt: DateTime.now(),
      messageCount: current.messageCount,
      lastMessageAt: current.lastMessageAt,
      completedAt: current.completedAt,
      usingMockFallback: current.usingMockFallback,
      previousSessionId: current.previousSessionId,
      evaluation: current.evaluation,
    );
  }

  @override
  Future<void> completeSession({
    required String sessionId,
    required ConversationEvaluation evaluation,
  }) async {
    if (failNextComplete || failNextWrite) {
      failNextComplete = false;
      failNextWrite = false;
      throw const FirestoreServiceException(
        'Simulated evaluation save failure',
        code: 'unavailable',
      );
    }
    final current = sessions[sessionId];
    if (current == null) {
      throw const FirestoreServiceException(
        'Session not found',
        code: 'not-found',
      );
    }
    sessions[sessionId] = PractiseSessionRecord(
      sessionId: current.sessionId,
      scenarioId: current.scenarioId,
      scenarioName: current.scenarioName,
      levelLabel: current.levelLabel,
      levelCode: current.levelCode,
      status: PractiseSessionStatus.completed,
      startedAt: current.startedAt,
      createdAt: current.createdAt,
      updatedAt: DateTime.now(),
      messageCount: current.messageCount,
      lastMessageAt: current.lastMessageAt,
      completedAt: DateTime.now(),
      usingMockFallback: current.usingMockFallback,
      previousSessionId: current.previousSessionId,
      evaluation: FirestorePractiseSessionService.evaluationToMap(evaluation)
        ..remove('evaluatedAt'),
    );
  }

  @override
  Future<PractiseSessionRecord?> getSession(String sessionId) async =>
      sessions[sessionId];

  @override
  Future<List<ConversationMessage>> getMessages(String sessionId) async {
    if (failNextGetMessages) {
      failNextGetMessages = false;
      throw const FirestoreServiceException(
        'Simulated message load failure',
        code: 'permission-denied',
      );
    }
    final list = List<ConversationMessage>.from(messages[sessionId] ?? const []);
    list.sort((a, b) => a.createdAt.compareTo(b.createdAt));
    return list;
  }

  @override
  Future<PractiseSessionRecord?> findLatestInProgress({
    required String scenarioId,
  }) async {
    if (failNextFindLatest) {
      failNextFindLatest = false;
      throw const FirestoreServiceException(
        'Simulated index/query failure',
        code: 'failed-precondition',
      );
    }
    final matches = sessions.values
        .where(
          (s) =>
              s.scenarioId == scenarioId &&
              s.status == PractiseSessionStatus.inProgress,
        )
        .toList()
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return matches.isEmpty ? null : matches.first;
  }

  @override
  Future<PractiseStatsSnapshot> loadStats() async {
    return PractiseActivityMetrics.aggregate(sessions.values);
  }
}
