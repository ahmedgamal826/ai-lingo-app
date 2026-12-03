import 'package:cloud_firestore/cloud_firestore.dart';

import 'conversation_models.dart';

/// Practice session status stored under `users/{uid}/practise/{sessionId}`.
abstract final class PractiseSessionStatus {
  static const inProgress = 'in_progress';
  static const completed = 'completed';
}

/// AI reply origin for persisted assistant messages.
abstract final class PractiseMessageSource {
  static const gemini = 'gemini';
  static const mock = 'mock';
}

class PractiseSessionRecord {
  const PractiseSessionRecord({
    required this.sessionId,
    required this.scenarioId,
    required this.scenarioName,
    required this.levelLabel,
    required this.levelCode,
    required this.status,
    required this.startedAt,
    required this.createdAt,
    required this.updatedAt,
    required this.messageCount,
    this.lastMessageAt,
    this.completedAt,
    this.usingMockFallback = false,
    this.previousSessionId,
    this.evaluation,
  });

  final String sessionId;
  final String scenarioId;
  final String scenarioName;
  final String levelLabel;
  final String levelCode;
  final String status;
  final DateTime startedAt;
  final DateTime createdAt;
  final DateTime updatedAt;
  final int messageCount;
  final DateTime? lastMessageAt;
  final DateTime? completedAt;
  final bool usingMockFallback;
  final String? previousSessionId;
  final Map<String, dynamic>? evaluation;

  bool get isInProgress => status == PractiseSessionStatus.inProgress;
  bool get isCompleted => status == PractiseSessionStatus.completed;

  Map<String, dynamic> toMap({bool useServerTimestamps = false}) {
    return {
      'sessionId': sessionId,
      'scenarioId': scenarioId,
      'scenarioName': scenarioName,
      'levelLabel': levelLabel,
      'levelCode': levelCode,
      'status': status,
      'startedAt': Timestamp.fromDate(startedAt),
      'createdAt': useServerTimestamps
          ? FieldValue.serverTimestamp()
          : Timestamp.fromDate(createdAt),
      'updatedAt': useServerTimestamps
          ? FieldValue.serverTimestamp()
          : Timestamp.fromDate(updatedAt),
      'messageCount': messageCount,
      if (lastMessageAt != null)
        'lastMessageAt': Timestamp.fromDate(lastMessageAt!),
      if (completedAt != null) 'completedAt': Timestamp.fromDate(completedAt!),
      'usingMockFallback': usingMockFallback,
      if (previousSessionId != null) 'previousSessionId': previousSessionId,
      if (evaluation != null) 'evaluation': evaluation,
    };
  }

  factory PractiseSessionRecord.fromDoc(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? const <String, dynamic>{};
    return PractiseSessionRecord.fromMap(doc.id, data);
  }

  factory PractiseSessionRecord.fromMap(
    String id,
    Map<String, dynamic> data,
  ) {
    return PractiseSessionRecord(
      sessionId: readString(data['sessionId']) ?? id,
      scenarioId: readString(data['scenarioId']) ?? '',
      scenarioName: readString(data['scenarioName']) ?? '',
      levelLabel: readString(data['levelLabel']) ?? '',
      levelCode: readString(data['levelCode']) ?? '',
      status: _normalizeStatus(readString(data['status'])),
      startedAt: readDate(data['startedAt']) ?? DateTime.now(),
      createdAt: readDate(data['createdAt']) ?? DateTime.now(),
      updatedAt: readDate(data['updatedAt']) ?? DateTime.now(),
      messageCount: readInt(data['messageCount']) ?? 0,
      lastMessageAt: readDate(data['lastMessageAt']),
      completedAt: readDate(data['completedAt']),
      usingMockFallback: data['usingMockFallback'] == true,
      previousSessionId: readString(data['previousSessionId']),
      evaluation: data['evaluation'] is Map
          ? Map<String, dynamic>.from(data['evaluation'] as Map)
          : null,
    );
  }

  static String _normalizeStatus(String? raw) {
    final value = (raw ?? '').trim().toLowerCase().replaceAll(' ', '_');
    if (value == PractiseSessionStatus.completed) {
      return PractiseSessionStatus.completed;
    }
    if (value == PractiseSessionStatus.inProgress || value.isEmpty) {
      return PractiseSessionStatus.inProgress;
    }
    // Unknown statuses stay as-is so callers can inspect them.
    return value;
  }

  static String? readString(dynamic value) {
    if (value == null) return null;
    if (value is String) return value;
    return value.toString();
  }

  static int? readInt(dynamic value) {
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value.trim());
    return null;
  }

  static DateTime? readDate(dynamic value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    if (value is String) return DateTime.tryParse(value);
    return null;
  }
}

class PractiseMessageRecord {
  const PractiseMessageRecord({
    required this.messageId,
    required this.text,
    required this.sender,
    required this.createdAt,
    this.source,
  });

  final String messageId;
  final String text;
  final String sender; // user | ai
  final DateTime createdAt;
  final String? source; // gemini | mock | null

  ConversationMessage toConversationMessage() {
    return ConversationMessage(
      id: messageId,
      sender: sender == 'user' ? MessageSender.user : MessageSender.ai,
      text: text,
      createdAt: createdAt,
      source: source,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'messageId': messageId,
      'text': text,
      'sender': sender,
      'timestamp': Timestamp.fromDate(createdAt),
      'createdAt': Timestamp.fromDate(createdAt),
      if (source != null) 'source': source,
    };
  }

  factory PractiseMessageRecord.fromDoc(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? const <String, dynamic>{};
    return PractiseMessageRecord(
      messageId: (data['messageId'] as String?) ?? doc.id,
      text: (data['text'] as String?) ?? '',
      sender: (data['sender'] as String?) ?? 'ai',
      createdAt: PractiseSessionRecord.readDate(data['createdAt']) ??
          PractiseSessionRecord.readDate(data['timestamp']) ??
          DateTime.now(),
      source: data['source'] as String?,
    );
  }
}

class PractiseStatsSnapshot {
  const PractiseStatsSnapshot({
    required this.completedSessions,
    required this.averageScorePercent,
    required this.inProgressSessions,
    this.scoredEvaluations = 0,
    this.minutesToday = 0,
    this.streakDays = 0,
    this.weekStart,
    this.weeklyMinutesByDay = const [0, 0, 0, 0, 0, 0, 0],
    this.previousWeekMinutes = 0,
    this.previousWeekHadActivity = false,
    this.averageGrammarScore,
    this.averageVocabularyScore,
    this.averageConversationScore,
    this.grammarScoredEvaluations = 0,
    this.vocabularyScoredEvaluations = 0,
    this.conversationScoredEvaluations = 0,
  });

  /// Meaningful completed conversations (`messageCount >= 2` or evaluation).
  final int completedSessions;

  /// Rounded mean of valid overall scores only (0 when [scoredEvaluations] is 0).
  final int averageScorePercent;

  final int inProgressSessions;

  /// Count of completed sessions that contributed a valid overall score.
  final int scoredEvaluations;

  /// Estimated practice minutes attributed to the local calendar day.
  final int minutesToday;

  /// Consecutive local practice days ending today or yesterday.
  final int streakDays;

  /// Monday 00:00 local for the week used by [weeklyMinutesByDay].
  final DateTime? weekStart;

  /// Seven daily minute totals Mon→Sun for [weekStart]'s week.
  final List<int> weeklyMinutesByDay;

  /// Total estimated minutes for the previous local week.
  final int previousWeekMinutes;

  /// True when at least one qualifying session fell in the previous week.
  final bool previousWeekHadActivity;

  /// Category averages from valid evaluations only (null when no evidence).
  final int? averageGrammarScore;
  final int? averageVocabularyScore;
  final int? averageConversationScore;

  final int grammarScoredEvaluations;
  final int vocabularyScoredEvaluations;
  final int conversationScoredEvaluations;

  bool get hasAverageScore => scoredEvaluations > 0;

  int get weeklyMinutesTotal =>
      weeklyMinutesByDay.fold(0, (total, value) => total + value);

  /// Percent change vs previous week; null when previous week had no activity.
  int? get weeklyPercentChange {
    if (!previousWeekHadActivity || previousWeekMinutes <= 0) return null;
    final delta = weeklyMinutesTotal - previousWeekMinutes;
    return ((delta * 100) / previousWeekMinutes).round();
  }
}
