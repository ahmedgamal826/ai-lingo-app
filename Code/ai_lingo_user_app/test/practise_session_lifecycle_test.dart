import 'package:ai_lingo_user_app/core/constants/app_assets.dart';
import 'package:ai_lingo_user_app/features/home/viewmodels/home_cubit.dart';
import 'package:ai_lingo_user_app/features/scenarios/data/scenario_conversation_profiles.dart';
import 'package:ai_lingo_user_app/features/scenarios/models/conversation_models.dart';
import 'package:ai_lingo_user_app/features/scenarios/models/practise_session_models.dart';
import 'package:ai_lingo_user_app/features/scenarios/models/scenario_models.dart';
import 'package:ai_lingo_user_app/features/scenarios/services/conversation_ai_exception.dart';
import 'package:ai_lingo_user_app/features/scenarios/services/conversation_ai_service.dart';
import 'package:ai_lingo_user_app/features/scenarios/services/mock_conversation_evaluation_service.dart';
import 'package:ai_lingo_user_app/features/scenarios/services/practise_session_service.dart';
import 'package:ai_lingo_user_app/features/scenarios/services/quota_fallback_conversation_ai_service.dart';
import 'package:ai_lingo_user_app/features/scenarios/services/restaurant_mock/restaurant_mock_conversation_ai_service.dart';
import 'package:ai_lingo_user_app/features/scenarios/viewmodels/conversation_cubit.dart';
import 'package:flutter_test/flutter_test.dart';

class _ScriptedAiService implements ConversationAiService {
  _ScriptedAiService({this.failOnReply = false});

  final bool failOnReply;
  int replyCalls = 0;

  @override
  PartnerAvailability get availability => PartnerAvailability.online;

  @override
  Future<ConversationMessage> createOpeningMessage({
    required ScenarioItem scenario,
    required ScenarioConversationProfile profile,
    String? levelLabel,
  }) async {
    return ConversationMessage(
      id: 'ai-open-1',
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
    replyCalls += 1;
    if (failOnReply) {
      throw const ConversationAiException(
        code: 'timeout',
        userMessage: 'Timed out',
      );
    }
    return ConversationMessage(
      id: 'ai-reply-$replyCalls',
      sender: MessageSender.ai,
      text: 'Partner reply to: $userMessage',
      createdAt: DateTime.now(),
      source: 'gemini',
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

  group('session lifecycle', () {
    test('creates a stable sessionId and does not recreate on restore', () async {
      final store = FakePractiseSessionService();
      final cubit = ConversationCubit(
        scenario: restaurant,
        levelLabel: 'B1 Intermediate',
        levelCode: 'B1',
        resumeLatestInProgress: false,
        aiService: _ScriptedAiService(),
        practiseSessionService: store,
      );

      await cubit.stream.firstWhere(
        (s) => s.messages.isNotEmpty && !s.isAiTyping,
      );
      final sessionId = cubit.state.sessionId;
      expect(sessionId, isNotEmpty);
      expect(store.createCalls, 1);
      expect(store.sessions[sessionId]?.status, PractiseSessionStatus.inProgress);

      await cubit.sendMessage('I want to book a table.');
      expect(store.messages[sessionId]!.where((m) => m.isUser).length, 1);
      expect(store.messages[sessionId]!.last.isAi, isTrue);
      expect(store.messages[sessionId]!.last.source, 'gemini');

      await cubit.close();

      final resumed = ConversationCubit(
        scenario: restaurant,
        levelLabel: 'B1 Intermediate',
        levelCode: 'B1',
        resumeLatestInProgress: true,
        aiService: _ScriptedAiService(),
        practiseSessionService: store,
      );
      await resumed.stream.firstWhere(
        (s) => s.messages.isNotEmpty && !s.isAiTyping,
      );
      expect(resumed.state.sessionId, sessionId);
      expect(resumed.state.isRestoredSession, isTrue);
      expect(resumed.state.messages.length, greaterThanOrEqualTo(3));
      expect(store.createCalls, 1);
      await resumed.close();
    });

    test('saves user message even when AI reply fails', () async {
      final store = FakePractiseSessionService();
      final cubit = ConversationCubit(
        scenario: restaurant,
        resumeLatestInProgress: false,
        aiService: _ScriptedAiService(failOnReply: true),
        practiseSessionService: store,
      );
      await cubit.stream.firstWhere(
        (s) => s.messages.isNotEmpty && !s.isAiTyping,
      );
      await cubit.sendMessage('Table for two please.');
      expect(cubit.state.messages.where((m) => m.isUser).length, 1);
      expect(
        store.messages[cubit.state.sessionId]!.any((m) => m.isUser),
        isTrue,
      );
      expect(cubit.state.messages.where((m) => m.isAi).length, 1);
      expect(cubit.state.isAiTyping, isFalse);
      expect(cubit.state.isSending, isFalse);
      await cubit.close();
    });

    test('prevents duplicate message persistence for the same id', () async {
      final store = FakePractiseSessionService();
      await store.createSession(
        sessionId: 's1',
        scenario: restaurant,
        levelLabel: 'B1',
        levelCode: 'B1',
      );
      final message = ConversationMessage(
        id: 'user-1',
        sender: MessageSender.user,
        text: 'Hello',
        createdAt: DateTime.now(),
      );
      await store.saveMessage(sessionId: 's1', message: message);
      await store.saveMessage(sessionId: 's1', message: message);
      expect(store.messages['s1']!.length, 1);
      expect(store.sessions['s1']!.messageCount, 1);
    });
  });

  group('restaurant restore + fallback', () {
    test('restores mock fallback and restaurant context from history', () async {
      final store = FakePractiseSessionService();
      final mock = RestaurantMockConversationAiService(latency: Duration.zero);
      final primary = _ScriptedAiService(
        failOnReply: true,
      );
      // Seed a completed in-progress conversation with mock replies.
      await store.createSession(
        sessionId: 'rest-1',
        scenario: restaurant,
        levelLabel: 'B1 Intermediate',
        levelCode: 'B1',
      );
      final history = <ConversationMessage>[
        ConversationMessage(
          id: 'ai-open',
          sender: MessageSender.ai,
          text: 'Welcome',
          createdAt: DateTime(2026, 1, 1, 12),
          source: 'mock',
        ),
        ConversationMessage(
          id: 'user-1',
          sender: MessageSender.user,
          text: 'I want to book a table.',
          createdAt: DateTime(2026, 1, 1, 12, 1),
        ),
        ConversationMessage(
          id: 'ai-1',
          sender: MessageSender.ai,
          text: 'How many people?',
          createdAt: DateTime(2026, 1, 1, 12, 2),
          source: 'mock',
        ),
        ConversationMessage(
          id: 'user-2',
          sender: MessageSender.user,
          text: '4 people.',
          createdAt: DateTime(2026, 1, 1, 12, 3),
        ),
        ConversationMessage(
          id: 'ai-2',
          sender: MessageSender.ai,
          text: 'What day and time?',
          createdAt: DateTime(2026, 1, 1, 12, 4),
          source: 'mock',
        ),
      ];
      for (final message in history) {
        await store.saveMessage(sessionId: 'rest-1', message: message);
      }
      await store.touchSession(sessionId: 'rest-1', usingMockFallback: true);

      final fallback = QuotaFallbackConversationAiService(
        primary: primary,
        fallback: mock,
      );
      final cubit = ConversationCubit(
        scenario: restaurant,
        resumeLatestInProgress: true,
        aiService: fallback,
        practiseSessionService: store,
      );
      await cubit.stream.firstWhere(
        (s) => s.messages.isNotEmpty && !s.isAiTyping,
      );

      expect(cubit.state.sessionId, 'rest-1');
      expect(cubit.state.isRestoredSession, isTrue);
      expect(fallback.isUsingFallback, isTrue);
      expect(mock.sessionContext.guestCount, 4);
      expect(cubit.state.messages.first.text, 'Welcome');
      // No duplicate opening.
      expect(
        cubit.state.messages.where((m) => m.text == 'Welcome').length,
        1,
      );
      await cubit.close();
    });
  });

  group('evaluation persistence', () {
    test('end & evaluate saves evaluation and marks completed', () async {
      final store = FakePractiseSessionService();
      final cubit = ConversationCubit(
        scenario: restaurant,
        resumeLatestInProgress: false,
        aiService: _ScriptedAiService(),
        evaluationService: MockConversationEvaluationService(latency: Duration.zero),
        practiseSessionService: store,
      );
      await cubit.stream.firstWhere(
        (s) => s.messages.isNotEmpty && !s.isAiTyping,
      );
      await cubit.sendMessage(
        'I would like to book a table for two people tonight please',
      );
      await cubit.sendMessage(
        'Tomorrow evening at eight would be perfect for us together',
      );
      await cubit.sendMessage(
        'Could we also have a quiet table near the window please',
      );

      final result = await cubit.endAndEvaluate();
      expect(result, isNotNull);
      expect(result!.hasSufficientEvidence, isTrue);
      expect(result.overallScore, isNotNull);
      expect(
        store.sessions[cubit.state.sessionId]!.status,
        PractiseSessionStatus.completed,
      );
      expect(
        store.sessions[cubit.state.sessionId]!.evaluation?['overallScore'],
        result.overallScore,
      );
      await cubit.close();
    });

    test('insufficient conversation returns zero scores without fake corrections',
        () async {
      final service = MockConversationEvaluationService(latency: Duration.zero);
      final evaluation = await service.evaluate(
        scenario: restaurant,
        profile: ScenarioConversationProfiles.forScenario(restaurant),
        levelLabel: 'B1 Intermediate',
        messages: [
          ConversationMessage(
            id: 'ai-1',
            sender: MessageSender.ai,
            text: 'Hello',
            createdAt: DateTime.now(),
          ),
          ConversationMessage(
            id: 'user-1',
            sender: MessageSender.user,
            text: 'Hi',
            createdAt: DateTime.now(),
          ),
        ],
      );
      expect(evaluation.hasSufficientEvidence, isFalse);
      expect(evaluation.overallScore, isNull);
      expect(evaluation.corrections, isEmpty);
    });

    test('evaluation save failure keeps recoverable pending result', () async {
      final store = FakePractiseSessionService();
      final cubit = ConversationCubit(
        scenario: restaurant,
        resumeLatestInProgress: false,
        aiService: _ScriptedAiService(),
        evaluationService: MockConversationEvaluationService(latency: Duration.zero),
        practiseSessionService: store,
      );
      await cubit.stream.firstWhere(
        (s) => s.messages.isNotEmpty && !s.isAiTyping,
      );
      await cubit.sendMessage(
        'I would like to book a table for two people tonight please',
      );
      await cubit.sendMessage(
        'Tomorrow evening at eight would be perfect for us together',
      );
      await cubit.sendMessage(
        'Could we also have a quiet table near the window please',
      );

      store.failNextComplete = true;
      final first = await cubit.endAndEvaluate();
      expect(first, isNull);
      expect(cubit.state.errorMessage, contains('saving failed'));
      expect(
        store.sessions[cubit.state.sessionId]!.status,
        PractiseSessionStatus.inProgress,
      );

      final second = await cubit.endAndEvaluate();
      expect(second, isNotNull);
      expect(
        store.sessions[cubit.state.sessionId]!.status,
        PractiseSessionStatus.completed,
      );
      await cubit.close();
    });
  });

  group('try again and home stats', () {
    test('try again previousSessionId creates a distinct new session', () async {
      final store = FakePractiseSessionService();
      await store.createSession(
        sessionId: 'old-1',
        scenario: restaurant,
        levelLabel: 'B1',
        levelCode: 'B1',
      );
      final cubit = ConversationCubit(
        scenario: restaurant,
        resumeLatestInProgress: false,
        previousSessionId: 'old-1',
        launchMode: PracticeLaunchMode.freshAttempt,
        aiService: _ScriptedAiService(),
        practiseSessionService: store,
      );
      await cubit.stream.firstWhere(
        (s) => s.messages.isNotEmpty && !s.isAiTyping,
      );
      expect(cubit.state.sessionId, isNot('old-1'));
      expect(store.sessions[cubit.state.sessionId]!.previousSessionId, 'old-1');
      expect(store.sessions.containsKey('old-1'), isTrue);
      await cubit.close();
    });

    test('home stats count only completed sessions', () async {
      final store = FakePractiseSessionService();
      await store.createSession(
        sessionId: 'a',
        scenario: restaurant,
        levelLabel: 'B1',
        levelCode: 'B1',
      );
      await store.createSession(
        sessionId: 'b',
        scenario: restaurant,
        levelLabel: 'B1',
        levelCode: 'B1',
      );
      await store.completeSession(
        sessionId: 'a',
        evaluation: ConversationEvaluation(
          overallScore: 80,
          overallSummary: 'ok',
          categoryScores: const [
            CategoryScore(label: 'Grammar', score: 80),
            CategoryScore(label: 'Vocabulary', score: 80),
            CategoryScore(label: 'Conversation', score: 80),
          ],
          corrections: const [],
          coachFeedback: 'Keep going',
          suggestedPhrases: const [],
          isMockEvaluation: true,
          scenario: restaurant,
          levelLabel: 'B1',
          categoryLabel: 'Restaurant',
        ),
      );

      final home = HomeCubit(practiseSessionService: store);
      await Future<void>.delayed(Duration.zero);
      await home.refreshPracticeStats();
      expect(home.state.stats.first.value, '1');
      expect(home.state.stats.last.value, '80%');
      await home.close();
    });
  });

}
