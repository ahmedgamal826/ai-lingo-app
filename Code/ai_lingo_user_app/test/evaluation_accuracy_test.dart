import 'package:ai_lingo_user_app/core/constants/app_assets.dart';
import 'package:ai_lingo_user_app/features/scenarios/data/scenario_conversation_profiles.dart';
import 'package:ai_lingo_user_app/features/scenarios/models/conversation_models.dart';
import 'package:ai_lingo_user_app/features/scenarios/models/practise_session_models.dart';
import 'package:ai_lingo_user_app/features/scenarios/models/scenario_models.dart';
import 'package:ai_lingo_user_app/features/scenarios/services/conversation_ai_service.dart';
import 'package:ai_lingo_user_app/features/scenarios/services/mock_conversation_evaluation_service.dart';
import 'package:ai_lingo_user_app/features/scenarios/services/practise_session_service.dart';
import 'package:ai_lingo_user_app/features/scenarios/viewmodels/conversation_cubit.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const restaurant = ScenarioItem(
    title: 'Restaurant',
    description: 'Order with confidence',
    meta: '8 min · Everyday',
    iconAsset: AppAssets.utensils,
  );
  final profile = ScenarioConversationProfiles.forScenario(restaurant);
  final service = MockConversationEvaluationService(latency: Duration.zero);

  ConversationMessage user(String text, {String id = 'u'}) => ConversationMessage(
        id: id,
        sender: MessageSender.user,
        text: text,
        createdAt: DateTime.now(),
      );

  ConversationMessage ai(String text) => ConversationMessage(
        id: 'a-${text.hashCode}',
        sender: MessageSender.ai,
        text: text,
        createdAt: DateTime.now(),
        source: 'mock',
      );

  group('evidence threshold', () {
    test('tiny replies can leave overall unavailable without fake scores',
        () async {
      final evaluation = await service.evaluate(
        scenario: restaurant,
        profile: profile,
        levelLabel: 'B1 Intermediate',
        levelCode: 'B1',
        messages: [
          ai('Welcome'),
          user('Hi'),
          user('Ok'),
        ],
      );
      expect(evaluation.overallScore, isNull);
      expect(
        evaluation.status,
        anyOf(
          EvaluationStatus.insufficientData,
          EvaluationStatus.partial,
        ),
      );
      expect(evaluation.suggestedPhrases, isNotEmpty);
      expect(
        evaluation.suggestedPhrases.any(
          (p) =>
              p.toLowerCase().contains('recommend') ||
              p.toLowerCase().contains('bill') ||
              p.toLowerCase().contains('menu'),
        ),
        isTrue,
      );
    });

    test('short but meaningful restaurant turns can score independently',
        () async {
      final evaluation = await service.evaluate(
        scenario: restaurant,
        profile: profile,
        levelLabel: 'B1 Intermediate',
        levelCode: 'B1',
        messages: [
          user('I want a table for two people tonight please.'),
          user('Bill please'),
        ],
      );
      expect(evaluation.availableCategoryCount, greaterThanOrEqualTo(1));
      expect(evaluation.hasSufficientEvidence, isTrue);
      expect(
        evaluation.status,
        anyOf(EvaluationStatus.partial, EvaluationStatus.evaluated),
      );
    });

    test('empty and punctuation-only messages are ignored', () async {
      final meaningful = MockConversationEvaluationService.meaningfulUserMessages([
        user('   '),
        user('???'),
        user('!!!'),
        user('I would like a table for two people please'),
      ]);
      expect(meaningful.length, 1);
    });

    test('sufficient conversation produces an evaluation', () async {
      final evaluation = await service.evaluate(
        scenario: restaurant,
        profile: profile,
        levelLabel: 'B1 Intermediate',
        levelCode: 'B1',
        messages: [
          ai('Welcome to the restaurant'),
          user('I would like to book a table for two people tonight'),
          user('Tomorrow evening at eight would be perfect for us'),
          user('Could we also have a quiet table near the window please'),
        ],
      );
      expect(evaluation.hasSufficientEvidence, isTrue);
      expect(evaluation.overallScore, isNotNull);
      expect(evaluation.overallScore! >= 0 && evaluation.overallScore! <= 100, isTrue);
      expect(evaluation.categoryScores.every((c) => c.isAvailable), isTrue);
    });
  });

  group('findings and scoring', () {
    test('AI messages are excluded from scoring evidence', () async {
      final evaluation = await service.evaluate(
        scenario: restaurant,
        profile: profile,
        levelLabel: 'B1 Intermediate',
        levelCode: 'B1',
        messages: [
          ai('I goes to the restaurant and I has many problems with grammar here'),
          ai('I want chicken and I are ready now for evaluation scoring words'),
          user('I would like to book a table for two people tonight please'),
          user('Tomorrow evening at eight would be perfect for us together'),
          user('Could we also have a quiet table near the window please'),
        ],
      );
      expect(evaluation.hasSufficientEvidence, isTrue);
      expect(
        evaluation.corrections.any((c) => c.originalText.contains('I goes')),
        isFalse,
      );
    });

    test('correct polite expressions are not marked as grammar errors', () async {
      final evaluation = await service.evaluate(
        scenario: restaurant,
        profile: profile,
        levelLabel: 'B1 Intermediate',
        levelCode: 'B1',
        messages: [
          user('I would like to book a table for two people tonight please'),
          user('Tomorrow evening at eight would be perfect for us together'),
          user('Could we also have a quiet table near the window please'),
        ],
      );
      expect(
        evaluation.corrections.where((c) => c.isGrammarError),
        isEmpty,
      );
    });

    test('actual grammar mistakes are detected by supported rules', () async {
      final evaluation = await service.evaluate(
        scenario: restaurant,
        profile: profile,
        levelLabel: 'B1 Intermediate',
        levelCode: 'B1',
        messages: [
          user('I are ready to book a table for two guests tonight please'),
          user('Tomorrow evening at eight would be perfect for us together'),
          user('Could we also have a quiet table near the window please'),
        ],
      );
      expect(
        evaluation.corrections.any((c) => c.ruleId == 'grammar:subject_verb_agreement_i'),
        isTrue,
      );
      expect(evaluation.scoreFor('Grammar'), lessThan(100));
    });

    test('style suggestions do not reduce Grammar score', () async {
      final withStyle = await service.evaluate(
        scenario: restaurant,
        profile: profile,
        levelLabel: 'B1 Intermediate',
        levelCode: 'B1',
        messages: [
          user('I want to book a table for two people tonight please wait'),
          user('Tomorrow evening at eight would be perfect for us together'),
          user('Could we also have a quiet table near the window please'),
        ],
      );
      final clean = await service.evaluate(
        scenario: restaurant,
        profile: profile,
        levelLabel: 'B1 Intermediate',
        levelCode: 'B1',
        messages: [
          user('We need a table for two people tonight if possible please'),
          user('Tomorrow evening at eight would be perfect for us together'),
          user('Could we also have a quiet table near the window please'),
        ],
      );
      expect(
        withStyle.corrections.any((c) => c.ruleId == 'style:politeness_i_want'),
        isTrue,
      );
      expect(withStyle.scoreFor('Grammar'), clean.scoreFor('Grammar'));
    });

    test('duplicate findings are removed by rule id', () async {
      final evaluation = await service.evaluate(
        scenario: restaurant,
        profile: profile,
        levelLabel: 'B1 Intermediate',
        levelCode: 'B1',
        messages: [
          user('I want to book a table for two people tonight please wait'),
          user('I want water with dinner if that is okay for the kitchen'),
          user('Tomorrow evening at eight would be perfect for us together'),
        ],
      );
      final styleHits = evaluation.corrections
          .where((c) => c.ruleId == 'style:politeness_i_want')
          .length;
      expect(styleHits, 1);
    });

    test('overall score is the rounded mean of available category scores',
        () async {
      final evaluation = await service.evaluate(
        scenario: restaurant,
        profile: profile,
        levelLabel: 'B1 Intermediate',
        levelCode: 'B1',
        messages: [
          user('I would like to book a table for two people tonight please'),
          user('Tomorrow evening at eight would be perfect for us together'),
          user('Could we also have a quiet table near the window please'),
        ],
      );
      final g = evaluation.scoreFor('Grammar')!;
      final v = evaluation.scoreFor('Vocabulary')!;
      final c = evaluation.scoreFor('Conversation')!;
      expect(evaluation.overallScore, ((g + v + c) / 3).round());
    });
  });

  group('CEFR handling', () {
    test('unknown level defaults to B1', () {
      expect(
        MockConversationEvaluationService.resolveLevelCode(null, 'Custom'),
        'B1',
      );
    });

    test('A2 suppresses politeness style suggestions', () async {
      final evaluation = await service.evaluate(
        scenario: restaurant,
        profile: profile,
        levelLabel: 'A2 Beginner',
        levelCode: 'A2',
        messages: [
          user('I want to book a table for two people tonight please wait'),
          user('Tomorrow evening at eight would be perfect for us together'),
          user('Could we also have a quiet table near the window please'),
        ],
      );
      expect(
        evaluation.corrections.any((c) => c.kind == EvaluationFindingKind.style),
        isFalse,
      );
    });

    test('B1 includes optional politeness style suggestions', () async {
      final evaluation = await service.evaluate(
        scenario: restaurant,
        profile: profile,
        levelLabel: 'B1 Intermediate',
        levelCode: 'B1',
        messages: [
          user('I want to book a table for two people tonight please wait'),
          user('Tomorrow evening at eight would be perfect for us together'),
          user('Could we also have a quiet table near the window please'),
        ],
      );
      expect(
        evaluation.corrections.any((c) => c.ruleId == 'style:politeness_i_want'),
        isTrue,
      );
    });
  });

  group('persistence and restore', () {
    test('evaluation is saved and reloaded without regenerating', () async {
      final store = FakePractiseSessionService();
      final ai = _LongReplyAi();
      final cubit = ConversationCubit(
        scenario: restaurant,
        levelLabel: 'B1 Intermediate',
        levelCode: 'B1',
        resumeLatestInProgress: false,
        aiService: ai,
        evaluationService: service,
        practiseSessionService: store,
      );
      await cubit.stream.firstWhere((s) => s.messages.isNotEmpty && !s.isAiTyping);
      await cubit.sendMessage(
        'I would like to book a table for two people tonight please',
      );
      await cubit.sendMessage(
        'Tomorrow evening at eight would be perfect for us together',
      );
      await cubit.sendMessage(
        'Could we also have a quiet table near the window please',
      );

      final first = await cubit.endAndEvaluate();
      expect(first, isNotNull);
      expect(store.sessions[cubit.state.sessionId]!.status, PractiseSessionStatus.completed);
      final savedOverall = first!.overallScore;

      // Second End & Evaluate must load saved evaluation, not invent a new one.
      final again = await cubit.endAndEvaluate();
      expect(again?.overallScore, savedOverall);
      expect(store.createCalls, 1);

      final sessionId = cubit.state.sessionId;
      await cubit.close();

      final restored = ConversationCubit(
        scenario: restaurant,
        levelLabel: 'B1 Intermediate',
        levelCode: 'B1',
        resumeSessionId: sessionId,
        resumeLatestInProgress: false,
        aiService: ai,
        evaluationService: service,
        practiseSessionService: store,
      );
      await restored.stream.firstWhere(
        (s) => s.status == ConversationStatus.evaluated || s.evaluation != null,
      );
      expect(restored.state.evaluation?.overallScore, savedOverall);
      expect(restored.state.status, ConversationStatus.evaluated);
      await restored.close();
    });
  });
}

class _LongReplyAi implements ConversationAiService {
  @override
  PartnerAvailability get availability => PartnerAvailability.demo;

  @override
  Future<ConversationMessage> createOpeningMessage({
    required ScenarioItem scenario,
    required ScenarioConversationProfile profile,
    String? levelLabel,
  }) async {
    return ConversationMessage(
      id: 'open',
      sender: MessageSender.ai,
      text: profile.openingMessage,
      createdAt: DateTime.now(),
      source: 'mock',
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
      id: 'ai-${DateTime.now().microsecondsSinceEpoch}',
      sender: MessageSender.ai,
      text: 'Thanks for sharing more details with me.',
      createdAt: DateTime.now(),
      source: 'mock',
    );
  }
}
