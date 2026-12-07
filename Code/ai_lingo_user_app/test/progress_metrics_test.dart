import 'package:ai_lingo_user_app/features/progress/viewmodels/progress_state.dart';
import 'package:ai_lingo_user_app/features/scenarios/models/practise_session_models.dart';
import 'package:ai_lingo_user_app/features/scenarios/services/practise_activity_metrics.dart';
import 'package:flutter_test/flutter_test.dart';

PractiseSessionRecord session({
  required String id,
  required String status,
  required int messageCount,
  required DateTime startedAt,
  DateTime? completedAt,
  DateTime? lastMessageAt,
  Object? overallScore,
  Object? grammarScore,
  Object? vocabularyScore,
  Object? conversationScore,
  String? evaluationStatus,
  bool? hasSufficientEvidence,
}) {
  return PractiseSessionRecord(
    sessionId: id,
    scenarioId: 'restaurant',
    scenarioName: 'Restaurant',
    levelLabel: 'B1 Intermediate',
    levelCode: 'B1',
    status: status,
    startedAt: startedAt,
    createdAt: startedAt,
    updatedAt: completedAt ?? lastMessageAt ?? startedAt,
    messageCount: messageCount,
    lastMessageAt: lastMessageAt,
    completedAt: completedAt,
    evaluation: overallScore == null &&
            grammarScore == null &&
            evaluationStatus == null
        ? null
        : {
            if (overallScore != null) 'overallScore': overallScore,
            if (grammarScore != null) 'grammarScore': grammarScore,
            if (vocabularyScore != null) 'vocabularyScore': vocabularyScore,
            if (conversationScore != null)
              'conversationScore': conversationScore,
            if (evaluationStatus != null) 'evaluationStatus': evaluationStatus,
            if (hasSufficientEvidence != null)
              'hasSufficientEvidence': hasSufficientEvidence,
          },
  );
}

void main() {
  // Thursday 14 May 2026 — week Mon 11 → Sun 17.
  final thursday = DateTime(2026, 5, 14, 12);

  group('weekly activity', () {
    test('daily bars sum to weekly total and week starts Monday', () {
      final monday = DateTime(2026, 5, 11, 10);
      final wednesday = DateTime(2026, 5, 13, 10);
      final snap = PractiseActivityMetrics.aggregate([
        session(
          id: 'm',
          status: PractiseSessionStatus.completed,
          messageCount: 4,
          startedAt: monday.subtract(const Duration(minutes: 10)),
          completedAt: monday,
          overallScore: 70,
        ),
        session(
          id: 'w',
          status: PractiseSessionStatus.completed,
          messageCount: 4,
          startedAt: wednesday.subtract(const Duration(minutes: 20)),
          completedAt: wednesday,
          overallScore: 80,
        ),
      ], now: thursday);

      expect(snap.weekStart, DateTime(2026, 5, 11));
      expect(snap.weeklyMinutesByDay.length, 7);
      expect(snap.weeklyMinutesByDay[0], 10); // Monday
      expect(snap.weeklyMinutesByDay[2], 20); // Wednesday
      expect(
        snap.weeklyMinutesByDay.fold(0, (a, b) => a + b),
        snap.weeklyMinutesTotal,
      );
      expect(snap.weeklyMinutesTotal, 30);
    });

    test('percent change is null when previous week had no activity', () {
      final snap = PractiseActivityMetrics.aggregate([
        session(
          id: 'only-this-week',
          status: PractiseSessionStatus.completed,
          messageCount: 3,
          startedAt: thursday.subtract(const Duration(minutes: 12)),
          completedAt: thursday,
          overallScore: 60,
        ),
      ], now: thursday);

      expect(snap.previousWeekHadActivity, isFalse);
      expect(snap.weeklyPercentChange, isNull);
    });

    test('percent change uses previous week minutes when available', () {
      final lastWednesday = DateTime(2026, 5, 6, 12);
      final snap = PractiseActivityMetrics.aggregate([
        session(
          id: 'prev',
          status: PractiseSessionStatus.completed,
          messageCount: 3,
          startedAt: lastWednesday.subtract(const Duration(minutes: 20)),
          completedAt: lastWednesday,
          overallScore: 50,
        ),
        session(
          id: 'curr',
          status: PractiseSessionStatus.completed,
          messageCount: 3,
          startedAt: thursday.subtract(const Duration(minutes: 30)),
          completedAt: thursday,
          overallScore: 70,
        ),
      ], now: thursday);

      expect(snap.previousWeekHadActivity, isTrue);
      expect(snap.previousWeekMinutes, 20);
      expect(snap.weeklyMinutesTotal, 30);
      expect(snap.weeklyPercentChange, 50);
    });
  });

  group('conversation counting', () {
    test('in-progress chats with messages count without needing End & evaluate',
        () {
      final snap = PractiseActivityMetrics.aggregate([
        session(
          id: 'open-chat',
          status: PractiseSessionStatus.inProgress,
          messageCount: 5,
          startedAt: thursday.subtract(const Duration(minutes: 15)),
          lastMessageAt: thursday,
        ),
        session(
          id: 'empty-shell',
          status: PractiseSessionStatus.inProgress,
          messageCount: 0,
          startedAt: thursday,
        ),
      ], now: thursday);

      expect(snap.completedSessions, 1);
      expect(snap.hasAverageScore, isFalse);
      expect(snap.averageScorePercent, 0);
      expect(snap.minutesToday, greaterThan(0));
    });

    test('keeps average score after session is reopened as inProgress', () {
      final snap = PractiseActivityMetrics.aggregate([
        session(
          id: 'reopened',
          status: PractiseSessionStatus.inProgress,
          messageCount: 6,
          startedAt: thursday.subtract(const Duration(minutes: 12)),
          lastMessageAt: thursday,
          overallScore: 74,
          grammarScore: 70,
          vocabularyScore: 78,
          conversationScore: 74,
        ),
      ], now: thursday);

      expect(snap.completedSessions, 1);
      expect(snap.hasAverageScore, isTrue);
      expect(snap.averageScorePercent, 74);
      expect(snap.averageGrammarScore, 70);
    });
  });

  group('category averages', () {
    test('averages available category scores independently', () {
      final snap = PractiseActivityMetrics.aggregate([
        session(
          id: 'a',
          status: PractiseSessionStatus.completed,
          messageCount: 4,
          startedAt: thursday.subtract(const Duration(minutes: 8)),
          completedAt: thursday,
          overallScore: 80,
          grammarScore: 70,
          vocabularyScore: 90,
          conversationScore: 80,
        ),
        session(
          id: 'b',
          status: PractiseSessionStatus.completed,
          messageCount: 4,
          startedAt: thursday.subtract(const Duration(minutes: 6)),
          completedAt: thursday,
          overallScore: 90,
          grammarScore: 90,
          // vocabulary missing on purpose
          conversationScore: 100,
        ),
        session(
          id: 'insufficient',
          status: PractiseSessionStatus.completed,
          messageCount: 3,
          startedAt: thursday.subtract(const Duration(minutes: 5)),
          completedAt: thursday,
          overallScore: 10,
          grammarScore: 10,
          evaluationStatus: 'insufficientData',
        ),
      ], now: thursday);

      expect(snap.averageScorePercent, 85);
      expect(snap.averageGrammarScore, 80);
      expect(snap.averageVocabularyScore, 90);
      expect(snap.averageConversationScore, 90);
    });

    test('missing categories stay null instead of zero', () {
      final snap = PractiseActivityMetrics.aggregate([
        session(
          id: 'overall-only',
          status: PractiseSessionStatus.completed,
          messageCount: 4,
          startedAt: thursday.subtract(const Duration(minutes: 5)),
          completedAt: thursday,
          overallScore: 72,
        ),
      ], now: thursday);

      expect(snap.hasAverageScore, isTrue);
      expect(snap.averageGrammarScore, isNull);
      expect(snap.averageVocabularyScore, isNull);
      expect(snap.averageConversationScore, isNull);
    });
  });

  group('ProgressState captions', () {
    test('streak and level captions avoid hardcoded defaults', () {
      const empty = ProgressState(isLoading: false, hasLoadedPractice: true);
      expect(empty.streakHeadline, 'Start a practice streak.');
      expect(empty.levelCaption, 'Level not set');

      final withLevel = ProgressState(
        isLoading: false,
        hasLoadedPractice: true,
        hasLoadedProfile: true,
        streakDays: 3,
        levelCode: 'B1',
        levelLabel: 'Intermediate',
        learningSince: DateTime(2026, 10, 12),
      );
      expect(withLevel.streakHeadline, '3 days. One great habit.');
      expect(
        withLevel.levelCaption,
        'B1 Intermediate · Learning since Oct 12, 2026',
      );
    });

    test('placeholders only while first load has no cache', () {
      const loading = ProgressState(isLoading: true);
      expect(loading.showPracticePlaceholders, isTrue);
      expect(loading.streakHeadline, 'Loading streak…');

      const refreshing = ProgressState(
        isLoading: false,
        isRefreshing: true,
        hasLoadedPractice: true,
        streakDays: 2,
        conversationsCompleted: 4,
      );
      expect(refreshing.showPracticePlaceholders, isFalse);
      expect(refreshing.streakHeadline, '2 days. One great habit.');
      expect(refreshing.conversationsCompleted, 4);
    });
  });
}
