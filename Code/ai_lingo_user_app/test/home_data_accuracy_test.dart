import 'package:ai_lingo_user_app/core/constants/app_strings.dart';
import 'package:ai_lingo_user_app/features/home/viewmodels/home_cubit.dart';
import 'package:ai_lingo_user_app/features/profile/models/learner_profile_model.dart';
import 'package:ai_lingo_user_app/features/progress/services/learner_progress_service.dart';
import 'package:ai_lingo_user_app/features/scenarios/models/conversation_models.dart';
import 'package:ai_lingo_user_app/features/scenarios/models/practise_session_models.dart';
import 'package:ai_lingo_user_app/features/scenarios/models/scenario_models.dart';
import 'package:ai_lingo_user_app/features/scenarios/services/practise_activity_metrics.dart';
import 'package:ai_lingo_user_app/features/scenarios/services/practise_session_service.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakePractiseService implements PractiseSessionService {
  _FakePractiseService(this.records);

  final List<PractiseSessionRecord> records;

  @override
  Future<PractiseStatsSnapshot> loadStats() async {
    return PractiseActivityMetrics.aggregate(records);
  }

  @override
  Future<PractiseSessionRecord> createSession({
    required String sessionId,
    required ScenarioItem scenario,
    required String levelLabel,
    required String levelCode,
    String? previousSessionId,
  }) =>
      throw UnimplementedError();

  @override
  Future<void> saveMessage({
    required String sessionId,
    required ConversationMessage message,
  }) =>
      throw UnimplementedError();

  @override
  Future<void> touchSession({
    required String sessionId,
    bool? usingMockFallback,
  }) =>
      throw UnimplementedError();

  @override
  Future<void> reopenSession({required String sessionId}) =>
      throw UnimplementedError();

  @override
  Future<void> completeSession({
    required String sessionId,
    required ConversationEvaluation evaluation,
  }) =>
      throw UnimplementedError();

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
}

PractiseSessionRecord session({
  required String id,
  required String status,
  required int messageCount,
  required DateTime startedAt,
  DateTime? completedAt,
  DateTime? lastMessageAt,
  Object? overallScore,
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
    evaluation: overallScore == null && evaluationStatus == null
        ? null
        : {
            if (overallScore != null) 'overallScore': overallScore,
            if (evaluationStatus != null) 'evaluationStatus': evaluationStatus,
            if (hasSufficientEvidence != null)
              'hasSufficientEvidence': hasSufficientEvidence,
          },
  );
}

void main() {
  final today = DateTime(2026, 5, 1, 12);
  final yesterday = today.subtract(const Duration(days: 1));

  group('PractiseActivityMetrics', () {
    test('10 / 15 produces 67% and matching slider fraction', () {
      expect(
        PractiseActivityMetrics.progressPercent(
          minutesDone: 10,
          minutesGoal: 15,
        ),
        67,
      );
      expect(
        PractiseActivityMetrics.progressFraction(
          minutesDone: 10,
          minutesGoal: 15,
        ),
        closeTo(10 / 15, 0.0001),
      );
    });

    test('zero target and above-target progress are safe', () {
      expect(
        PractiseActivityMetrics.progressPercent(
          minutesDone: 10,
          minutesGoal: 0,
        ),
        0,
      );
      expect(
        PractiseActivityMetrics.progressPercent(
          minutesDone: 20,
          minutesGoal: 15,
        ),
        100,
      );
      expect(
        PractiseActivityMetrics.progressFraction(
          minutesDone: 20,
          minutesGoal: 15,
        ),
        1.0,
      );
    });

    test('counts meaningful completed sessions and excludes empty shells', () {
      final snap = PractiseActivityMetrics.aggregate([
        session(
          id: 'a',
          status: PractiseSessionStatus.completed,
          messageCount: 4,
          startedAt: today.subtract(const Duration(minutes: 10)),
          completedAt: today,
          overallScore: 40,
        ),
        // Older docs may omit messageCount but still store an evaluation.
        session(
          id: 'b',
          status: PractiseSessionStatus.completed,
          messageCount: 0,
          startedAt: today.subtract(const Duration(minutes: 8)),
          completedAt: today,
          overallScore: 90,
        ),
        // Empty completed shell with no evaluation must stay excluded.
        session(
          id: 'empty',
          status: PractiseSessionStatus.completed,
          messageCount: 0,
          startedAt: today,
          completedAt: today,
        ),
        session(
          id: 'c',
          status: PractiseSessionStatus.inProgress,
          messageCount: 3,
          startedAt: today,
        ),
      ], now: today);

      expect(snap.completedSessions, 2);
      expect(snap.inProgressSessions, 1);
      expect(snap.averageScorePercent, 65);
      expect(snap.scoredEvaluations, 2);
    });

    test('excludes insufficient evaluations from average', () {
      final snap = PractiseActivityMetrics.aggregate([
        session(
          id: 'good',
          status: PractiseSessionStatus.completed,
          messageCount: 5,
          startedAt: today.subtract(const Duration(minutes: 8)),
          completedAt: today,
          overallScore: 80,
        ),
        session(
          id: 'bad',
          status: PractiseSessionStatus.completed,
          messageCount: 3,
          startedAt: today.subtract(const Duration(minutes: 5)),
          completedAt: today,
          overallScore: 10,
          evaluationStatus: 'insufficientData',
        ),
        session(
          id: 'null-overall',
          status: PractiseSessionStatus.completed,
          messageCount: 3,
          startedAt: today.subtract(const Duration(minutes: 4)),
          completedAt: today,
          evaluationStatus: 'partial',
          hasSufficientEvidence: true,
        ),
      ], now: today);

      expect(snap.scoredEvaluations, 1);
      expect(snap.averageScorePercent, 80);
      expect(snap.hasAverageScore, isTrue);
    });

    test('minutes today and streak use local day boundaries', () {
      final snap = PractiseActivityMetrics.aggregate([
        session(
          id: 'today',
          status: PractiseSessionStatus.completed,
          messageCount: 4,
          startedAt: today.subtract(const Duration(minutes: 10)),
          completedAt: today,
          overallScore: 50,
        ),
        session(
          id: 'yesterday',
          status: PractiseSessionStatus.completed,
          messageCount: 4,
          startedAt: yesterday.subtract(const Duration(minutes: 6)),
          completedAt: yesterday,
          overallScore: 60,
        ),
      ], now: today);

      expect(snap.minutesToday, 10);
      expect(snap.streakDays, 2);
    });
  });

  group('HomeCubit aggregation', () {
    test('loads conversations, words, average, momentum from services', () async {
      final progress = LearnerProgressService.instance
        ..wordsSaved = 0
        ..conversationsCompleted = 0
        ..averageScorePercent = 0
        ..minutesDone = 0
        ..minutesGoal = 15
        ..streakDays = 0;

      final practise = _FakePractiseService([
        session(
          id: 's1',
          status: PractiseSessionStatus.completed,
          messageCount: 5,
          startedAt: DateTime.now().subtract(const Duration(minutes: 10)),
          completedAt: DateTime.now(),
          overallScore: 40,
        ),
        session(
          id: 's2',
          status: PractiseSessionStatus.completed,
          messageCount: 4,
          startedAt: DateTime.now().subtract(const Duration(minutes: 8)),
          completedAt: DateTime.now(),
          overallScore: 44,
        ),
      ]);

      final vocabWords = [
        {
          'id': 'w1',
          'word': 'Accommodate',
          'meaning': 'To provide what someone needs',
          'phonetic': '/əˈkɒmədeɪt/',
          'favorite': true,
        },
        {
          'id': 'w2',
          'word': 'Resilient',
          'meaning': 'Able to recover quickly',
          'favorite': false,
        },
      ];

      final cubit = HomeCubit(
        practiseSessionService: practise,
        progressService: progress,
        vocabularyLoader: () async => vocabWords,
        profile: const LearnerProfileModel(dailyGoal: '15 min'),
      );

      await cubit.refreshHomeData();

      expect(cubit.state.stats[0].label, AppStrings.conversationsLabel);
      expect(cubit.state.stats[0].value, '2');
      expect(cubit.state.stats[1].value, '2');
      expect(cubit.state.stats[2].value, '42%');
      expect(cubit.state.savedWord.word, 'Accommodate');
      expect(cubit.state.minutesGoal, 15);
      expect(cubit.state.progressPercent, cubit.state.minutesDone == 0
          ? 0
          : PractiseActivityMetrics.progressPercent(
              minutesDone: cubit.state.minutesDone,
              minutesGoal: cubit.state.minutesGoal,
            ));
      expect(
        cubit.state.progressFraction,
        closeTo(cubit.state.progressPercent / 100, 0.0001),
      );

      await cubit.close();
    });

    test('shows -- average when no valid evaluations exist', () async {
      final cubit = HomeCubit(
        practiseSessionService: _FakePractiseService(const []),
        progressService: LearnerProgressService.instance,
        vocabularyLoader: () async => const <Map<String, dynamic>>[],
        profile: const LearnerProfileModel(dailyGoal: '15 min'),
      );
      await cubit.refreshHomeData();
      expect(cubit.state.stats[2].value, '--');
      expect(cubit.state.savedWord.isEmpty, isTrue);
      await cubit.close();
    });
  });
}
