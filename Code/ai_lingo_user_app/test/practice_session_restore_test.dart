import 'package:ai_lingo_user_app/core/constants/app_assets.dart';
import 'package:ai_lingo_user_app/features/scenarios/models/conversation_models.dart';
import 'package:ai_lingo_user_app/features/scenarios/models/practise_session_models.dart';
import 'package:ai_lingo_user_app/features/scenarios/models/scenario_models.dart';
import 'package:ai_lingo_user_app/features/scenarios/services/conversation_ai_service.dart';
import 'package:ai_lingo_user_app/features/scenarios/services/mock_conversation_evaluation_service.dart';
import 'package:ai_lingo_user_app/features/scenarios/services/practise_session_service.dart';
import 'package:ai_lingo_user_app/features/scenarios/services/quota_fallback_conversation_ai_service.dart';
import 'package:ai_lingo_user_app/features/scenarios/services/restaurant_mock/restaurant_mock_conversation_ai_service.dart';
import 'package:ai_lingo_user_app/features/scenarios/viewmodels/conversation_cubit.dart';
import 'package:flutter_test/flutter_test.dart';

class _ScriptedAiService implements ConversationAiService {
  int openingCalls = 0;

  @override
  PartnerAvailability get availability => PartnerAvailability.online;

  @override
  Future<ConversationMessage> createOpeningMessage({
    required ScenarioItem scenario,
    required ScenarioConversationProfile profile,
    String? levelLabel,
  }) async {
    openingCalls += 1;
    return ConversationMessage(
      id: 'ai-open-$openingCalls',
      sender: MessageSender.ai,
      text: profile.openingMessage,
      createdAt: DateTime.now(),
      source: 'gemini',
    );
  }

  @override
  Future<ConversationMessage> generateReply({
    required ScenarioItem scenario,
    required ScenarioConversationProfile profile,
    required List<ConversationMessage> history,
    required String userMessage,
    String? levelLabel,
  }) async {
    return ConversationMessage(
      id: 'ai-reply-${DateTime.now().microsecondsSinceEpoch}',
      sender: MessageSender.ai,
      text: 'Partner reply to: $userMessage',
      createdAt: DateTime.now(),
      source: 'gemini',
    );
  }
}

ConversationEvaluation _sampleEvaluation(ScenarioItem scenario) {
  return ConversationEvaluation(
    overallScore: 82,
    overallSummary: 'Solid practice',
    categoryScores: const [
      CategoryScore(label: 'Grammar', score: 80),
      CategoryScore(label: 'Vocabulary', score: 84),
      CategoryScore(label: 'Conversation', score: 82),
    ],
    corrections: const [],
    coachFeedback: 'Keep going',
    suggestedPhrases: const ['Could I reserve a table?'],
    isMockEvaluation: true,
    scenario: scenario,
    levelLabel: 'B1 Intermediate',
    levelCode: 'B1',
    categoryLabel: 'Restaurant',
    hasSufficientEvidence: true,
  );
}

Future<void> _seedHistory(
  FakePractiseSessionService store, {
  required String sessionId,
  required ScenarioItem scenario,
  bool completed = false,
  bool usingMockFallback = false,
}) async {
  await store.createSession(
    sessionId: sessionId,
    scenario: scenario,
    levelLabel: 'B1 Intermediate',
    levelCode: 'B1',
  );
  final history = <ConversationMessage>[
    ConversationMessage(
      id: 'ai-open',
      sender: MessageSender.ai,
      text: 'Welcome',
      createdAt: DateTime(2026, 1, 1, 12),
      source: usingMockFallback ? 'mock' : 'gemini',
    ),
    ConversationMessage(
      id: 'user-1',
      sender: MessageSender.user,
      text: 'I want to book a table for four people please.',
      createdAt: DateTime(2026, 1, 1, 12, 1),
    ),
    ConversationMessage(
      id: 'ai-1',
      sender: MessageSender.ai,
      text: 'What day and time?',
      createdAt: DateTime(2026, 1, 1, 12, 2),
      source: usingMockFallback ? 'mock' : 'gemini',
    ),
  ];
  for (final message in history) {
    await store.saveMessage(sessionId: sessionId, message: message);
  }
  if (usingMockFallback) {
    await store.touchSession(sessionId: sessionId, usingMockFallback: true);
  }
  if (completed) {
    await store.completeSession(
      sessionId: sessionId,
      evaluation: _sampleEvaluation(scenario),
    );
  }
}

void main() {
  const restaurant = ScenarioItem(
    title: 'Restaurant',
    description: 'Order with confidence',
    meta: '8 min · Everyday',
    iconAsset: AppAssets.utensils,
  );

  group('Continue Learning', () {
    test('preserves sessionId, restores history, and does not create a session',
        () async {
      final store = FakePractiseSessionService();
      await _seedHistory(
        store,
        sessionId: 'completed-1',
        scenario: restaurant,
        completed: true,
      );
      final createBefore = store.createCalls;
      final evaluationBefore = store.sessions['completed-1']!.evaluation;
      final ai = _ScriptedAiService();
      final seeds = List<ConversationMessage>.from(
        store.messages['completed-1']!,
      );

      final cubit = ConversationCubit(
        scenario: restaurant,
        levelLabel: 'B1 Intermediate',
        levelCode: 'B1',
        resumeSessionId: 'completed-1',
        seedMessages: seeds,
        resumeLatestInProgress: false,
        launchMode: PracticeLaunchMode.continueSession,
        aiService: ai,
        practiseSessionService: store,
      );

      // Seeds paint immediately — no long restoring spinner required.
      expect(cubit.state.messages, isNotEmpty);
      expect(cubit.state.isRestoring, isFalse);

      await cubit.stream.firstWhere(
        (s) =>
            s.sessionId == 'completed-1' &&
            s.messages.length >= 3 &&
            !s.isRestoring &&
            !s.isAiTyping,
      );

      expect(cubit.state.sessionId, 'completed-1');
      expect(
        store.sessions['completed-1']!.status,
        PractiseSessionStatus.inProgress,
      );
      expect(store.sessions['completed-1']!.evaluation, evaluationBefore);
      expect(cubit.state.messages.map((m) => m.id).toList(), [
        'ai-open',
        'user-1',
        'ai-1',
      ]);
      expect(cubit.state.messages.first.sender, MessageSender.ai);
      expect(cubit.state.messages[1].sender, MessageSender.user);
      expect(cubit.state.evaluation, isNull);
      expect(cubit.state.status, ConversationStatus.active);
      expect(cubit.state.canSend, isTrue);
      expect(ai.openingCalls, 0);
      expect(store.createCalls, createBefore);
      await cubit.close();
    });

    test('seeded continue does not call Gemini opening', () async {
      final store = FakePractiseSessionService();
      await _seedHistory(
        store,
        sessionId: 'seeded-1',
        scenario: restaurant,
        completed: true,
      );
      final ai = _ScriptedAiService();
      final cubit = ConversationCubit(
        scenario: restaurant,
        resumeSessionId: 'seeded-1',
        seedMessages: store.messages['seeded-1'],
        launchMode: PracticeLaunchMode.continueSession,
        aiService: ai,
        practiseSessionService: store,
      );
      await Future<void>.delayed(Duration.zero);
      expect(ai.openingCalls, 0);
      expect(cubit.state.messages.first.id, 'ai-open');
      await cubit.close();
    });

    test('can send a new message after continue restore', () async {
      final store = FakePractiseSessionService();
      await _seedHistory(
        store,
        sessionId: 'chat-1',
        scenario: restaurant,
        completed: true,
      );
      final ai = _ScriptedAiService();
      final cubit = ConversationCubit(
        scenario: restaurant,
        resumeSessionId: 'chat-1',
        seedMessages: store.messages['chat-1'],
        launchMode: PracticeLaunchMode.continueSession,
        aiService: ai,
        practiseSessionService: store,
      );
      await cubit.stream.firstWhere((s) => s.canSend);
      final before = cubit.state.messages.length;
      await cubit.sendMessage('Could we sit by the window please?');
      expect(cubit.state.messages.length, greaterThan(before));
      expect(cubit.state.messages.any((m) => m.isUser), isTrue);
      expect(cubit.state.sessionId, 'chat-1');
      await cubit.close();
    });

    test('restores exact in-progress session without forking', () async {
      final store = FakePractiseSessionService();
      await _seedHistory(
        store,
        sessionId: 'progress-1',
        scenario: restaurant,
      );
      final createBefore = store.createCalls;

      final cubit = ConversationCubit(
        scenario: restaurant,
        resumeSessionId: 'progress-1',
        launchMode: PracticeLaunchMode.continueSession,
        aiService: _ScriptedAiService(),
        practiseSessionService: store,
      );

      await cubit.stream.firstWhere(
        (s) => s.messages.isNotEmpty && !s.isRestoring,
      );

      expect(cubit.state.sessionId, 'progress-1');
      expect(cubit.state.isRestoredSession, isTrue);
      expect(store.createCalls, createBefore);
      expect(
        cubit.state.messages.where((m) => m.text == 'Welcome').length,
        1,
      );
      await cubit.close();
    });
  });

  group('Restaurant entry restore', () {
    test('restores latest eligible in-progress session', () async {
      final store = FakePractiseSessionService();
      await _seedHistory(
        store,
        sessionId: 'older',
        scenario: restaurant,
      );
      await Future<void>.delayed(const Duration(milliseconds: 2));
      await _seedHistory(
        store,
        sessionId: 'newer',
        scenario: restaurant,
      );
      // Touch newer so updatedAt wins clearly.
      await store.touchSession(sessionId: 'newer');

      final cubit = ConversationCubit(
        scenario: restaurant,
        launchMode: PracticeLaunchMode.autoResumeOrNew,
        resumeLatestInProgress: true,
        aiService: _ScriptedAiService(),
        practiseSessionService: store,
      );

      await cubit.stream.firstWhere(
        (s) => s.messages.isNotEmpty && !s.isRestoring,
      );

      expect(cubit.state.sessionId, 'newer');
      expect(cubit.state.messages.length, 3);
      expect(cubit.state.messages.first.createdAt.isBefore(
        cubit.state.messages.last.createdAt,
      ), isTrue);
      await cubit.close();
    });

    test('creates a new session only when no in-progress exists', () async {
      final store = FakePractiseSessionService();
      final ai = _ScriptedAiService();
      final cubit = ConversationCubit(
        scenario: restaurant,
        launchMode: PracticeLaunchMode.autoResumeOrNew,
        aiService: ai,
        practiseSessionService: store,
      );

      await cubit.stream.firstWhere(
        (s) => s.messages.isNotEmpty && !s.isRestoring,
      );

      expect(store.createCalls, 1);
      expect(ai.openingCalls, 1);
      expect(cubit.state.isRestoredSession, isFalse);
      await cubit.close();
    });

    test('does not create another session during a second restore of same store',
        () async {
      final store = FakePractiseSessionService();
      await _seedHistory(
        store,
        sessionId: 'stable-1',
        scenario: restaurant,
      );
      final createBefore = store.createCalls;

      final first = ConversationCubit(
        scenario: restaurant,
        aiService: _ScriptedAiService(),
        practiseSessionService: store,
      );
      await first.stream.firstWhere(
        (s) => s.messages.isNotEmpty && !s.isRestoring,
      );
      expect(first.state.sessionId, 'stable-1');
      await first.close();

      final second = ConversationCubit(
        scenario: restaurant,
        aiService: _ScriptedAiService(),
        practiseSessionService: store,
      );
      await second.stream.firstWhere(
        (s) => s.messages.isNotEmpty && !s.isRestoring,
      );
      expect(second.state.sessionId, 'stable-1');
      expect(store.createCalls, createBefore);
      await second.close();
    });
  });

  group('restore errors and context', () {
    test('message-loading failure is not treated as empty conversation',
        () async {
      final store = FakePractiseSessionService();
      await _seedHistory(
        store,
        sessionId: 'broken-load',
        scenario: restaurant,
      );
      store.failNextGetMessages = true;

      final cubit = ConversationCubit(
        scenario: restaurant,
        resumeSessionId: 'broken-load',
        launchMode: PracticeLaunchMode.continueSession,
        aiService: _ScriptedAiService(),
        practiseSessionService: store,
      );

      await cubit.stream.firstWhere(
        (s) => s.status == ConversationStatus.error && !s.isRestoring,
      );

      expect(cubit.state.messages, isEmpty);
      expect(cubit.state.canRetryRestore, isTrue);
      expect(cubit.state.errorMessage, contains('message'));
      await cubit.close();
    });

    test('findLatest failure is not treated as empty conversation', () async {
      final store = FakePractiseSessionService()..failNextFindLatest = true;
      final cubit = ConversationCubit(
        scenario: restaurant,
        launchMode: PracticeLaunchMode.autoResumeOrNew,
        aiService: _ScriptedAiService(),
        practiseSessionService: store,
      );

      await cubit.stream.firstWhere(
        (s) => s.status == ConversationStatus.error && !s.isRestoring,
      );

      expect(cubit.state.messages, isEmpty);
      expect(store.createCalls, 0);
      expect(cubit.state.canRetryRestore, isTrue);
      await cubit.close();
    });

    test('restores mock fallback and restaurant context without new opening',
        () async {
      final store = FakePractiseSessionService();
      await _seedHistory(
        store,
        sessionId: 'mock-ctx',
        scenario: restaurant,
        usingMockFallback: true,
      );
      // Extra turn so guestCount hydrates.
      await store.saveMessage(
        sessionId: 'mock-ctx',
        message: ConversationMessage(
          id: 'user-2',
          sender: MessageSender.user,
          text: '4 people.',
          createdAt: DateTime(2026, 1, 1, 12, 3),
        ),
      );
      await store.saveMessage(
        sessionId: 'mock-ctx',
        message: ConversationMessage(
          id: 'ai-2',
          sender: MessageSender.ai,
          text: 'What day and time?',
          createdAt: DateTime(2026, 1, 1, 12, 4),
          source: 'mock',
        ),
      );

      final mock = RestaurantMockConversationAiService(latency: Duration.zero);
      final fallback = QuotaFallbackConversationAiService(
        primary: _ScriptedAiService(),
        fallback: mock,
      );
      final cubit = ConversationCubit(
        scenario: restaurant,
        resumeSessionId: 'mock-ctx',
        launchMode: PracticeLaunchMode.continueSession,
        aiService: fallback,
        practiseSessionService: store,
      );

      await cubit.stream.firstWhere(
        (s) => s.messages.isNotEmpty && !s.isRestoring,
      );

      expect(fallback.isUsingFallback, isTrue);
      expect(mock.sessionContext.guestCount, 4);
      expect(
        cubit.state.messages.where((m) => m.id == 'ai-open').length,
        1,
      );
      await cubit.close();
    });
  });

  group('Try Again', () {
    test('creates a new session and leaves completed evaluation untouched',
        () async {
      final store = FakePractiseSessionService();
      await _seedHistory(
        store,
        sessionId: 'done-1',
        scenario: restaurant,
        completed: true,
      );
      final evaluationBefore = store.sessions['done-1']!.evaluation;

      final cubit = ConversationCubit(
        scenario: restaurant,
        previousSessionId: 'done-1',
        launchMode: PracticeLaunchMode.freshAttempt,
        aiService: _ScriptedAiService(),
        evaluationService:
            MockConversationEvaluationService(latency: Duration.zero),
        practiseSessionService: store,
      );

      await cubit.stream.firstWhere(
        (s) => s.messages.isNotEmpty && !s.isRestoring,
      );

      expect(cubit.state.sessionId, isNot('done-1'));
      expect(store.sessions[cubit.state.sessionId]!.previousSessionId, 'done-1');
      expect(store.sessions['done-1']!.evaluation, evaluationBefore);
      expect(cubit.state.messages.length, 1);
      expect(cubit.state.messages.single.isAi, isTrue);
      await cubit.close();
    });
  });
}
