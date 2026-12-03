import 'package:ai_lingo_user_app/core/constants/app_assets.dart';
import 'package:ai_lingo_user_app/features/scenarios/data/scenario_conversation_profiles.dart';
import 'package:ai_lingo_user_app/features/scenarios/models/conversation_models.dart';
import 'package:ai_lingo_user_app/features/scenarios/models/scenario_models.dart';
import 'package:ai_lingo_user_app/features/scenarios/services/mock_conversation_evaluation_service.dart';
import 'package:ai_lingo_user_app/features/scenarios/services/practise_session_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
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

  ScenarioItem item(String title) => ScenarioItem(
        title: title,
        description: 'Practice',
        meta: '8 min',
        iconAsset: AppAssets.utensils,
      );

  group('honest scoring for weak chats', () {
    test('gibberish plus greeting plus one short line is not near-perfect',
        () async {
      final restaurant = item('Restaurant');
      final evaluation = await service.evaluate(
        scenario: restaurant,
        profile: ScenarioConversationProfiles.forScenario(restaurant),
        levelLabel: 'B1 Intermediate',
        levelCode: 'B1',
        messages: [
          ai('Welcome to Olive & Thyme!'),
          user('rtyry'),
          ai('Sorry — I did not catch that.'),
          user('hello'),
          ai('Hi there!'),
          user('I want to book a table.'),
        ],
      );

      expect(
        MockConversationEvaluationService.isGibberish('rtyry'),
        isTrue,
      );
      expect(
        MockConversationEvaluationService.isGreetingOnly('hello'),
        isTrue,
      );

      // Must not look like an excellent attempt.
      expect(evaluation.scoreFor('Grammar') ?? 0, lessThan(85));
      expect(evaluation.scoreFor('Vocabulary') ?? 0, lessThan(85));
      expect(evaluation.scoreFor('Conversation') ?? 0, lessThan(80));
      if (evaluation.overallScore != null) {
        expect(evaluation.overallScore, lessThan(85));
      }
      expect(
        evaluation.corrections.any((c) => c.kind == EvaluationFindingKind.style),
        isTrue,
      );
    });
  });

  group('independent category evidence', () {
    test('tiny fragments leave all categories unavailable', () async {
      final restaurant = item('Restaurant');
      final evaluation = await service.evaluate(
        scenario: restaurant,
        profile: ScenarioConversationProfiles.forScenario(restaurant),
        levelLabel: 'B1 Intermediate',
        levelCode: 'B1',
        messages: [ai('Hi'), user('Hi'), user('Ok')],
      );
      expect(evaluation.status, EvaluationStatus.insufficientData);
      expect(evaluation.overallScore, isNull);
      expect(evaluation.categoryScores.every((c) => !c.isAvailable), isTrue);
      expect(evaluation.coachFeedback, contains('not a low score'));
      expect(evaluation.suggestedPhrases, isNotEmpty);
    });

    test('restaurant booking shorts still get scores', () async {
      final restaurant = item('At a restaurant');
      final evaluation = await service.evaluate(
        scenario: restaurant,
        profile: ScenarioConversationProfiles.forScenario(restaurant),
        levelLabel: 'B1 Intermediate',
        levelCode: 'B1',
        messages: [
          ai('How many guests?'),
          user('4 people', id: 'party'),
          ai('Which day and time?'),
          user('Tomoow atin 8 PM.', id: 'time'),
          ai('Noted.'),
          user('I want to book a table.', id: 'book'),
        ],
      );
      expect(evaluation.status, isNot(EvaluationStatus.insufficientData));
      expect(evaluation.availableCategoryCount, greaterThanOrEqualTo(2));
      expect(evaluation.overallScore, isNotNull);
      expect(
        evaluation.corrections.any(
          (c) =>
              c.ruleId == 'grammar:at_before_time' ||
              c.kind == EvaluationFindingKind.spelling,
        ),
        isTrue,
      );
    });

    test('one meaningful career answer can score some categories', () async {
      final career = item('Job interview');
      final evaluation = await service.evaluate(
        scenario: career,
        profile: ScenarioConversationProfiles.forScenario(career),
        levelLabel: 'B1 Intermediate',
        levelCode: 'B1',
        messages: [
          ai('Tell me about yourself'),
          user(
            'I have experience with customer support and I enjoy helping people solve problems.',
            id: 'u1',
          ),
        ],
      );
      expect(evaluation.status, isNot(EvaluationStatus.insufficientData));
      expect(evaluation.availableCategoryCount, greaterThanOrEqualTo(1));
      expect(
        evaluation.categoryScores.any((c) => c.label == 'Grammar' && c.isAvailable) ||
            evaluation.categoryScores
                .any((c) => c.label == 'Vocabulary' && c.isAvailable) ||
            evaluation.categoryScores
                .any((c) => c.label == 'Conversation' && c.isAvailable),
        isTrue,
      );
      expect(
        evaluation.suggestedPhrases.any(
          (p) =>
              p.toLowerCase().contains('experience') ||
              p.toLowerCase().contains('responsib') ||
              p.toLowerCase().contains('skill'),
        ),
        isTrue,
      );
      expect(
        evaluation.suggestedPhrases.any((p) => p.toLowerCase().contains('bill')),
        isFalse,
      );
    });

    test('overall uses only available categories', () async {
      final travel = item('Travel');
      final evaluation = await service.evaluate(
        scenario: travel,
        profile: ScenarioConversationProfiles.forScenario(travel),
        levelLabel: 'B1 Intermediate',
        levelCode: 'B1',
        messages: [
          ai('Need directions?'),
          user('I need directions to the metro station near the hotel please.'),
          user('Could I also get a late checkout tomorrow morning?'),
        ],
      );
      final available = evaluation.categoryScores.where((c) => c.isAvailable);
      if (available.length >= 2) {
        expect(evaluation.overallScore, isNotNull);
        final mean = (available.map((c) => c.score!).reduce((a, b) => a + b) /
                available.length)
            .round();
        expect(evaluation.overallScore, mean);
      }
    });

    test('politeness is not a grammar error in restaurant', () async {
      final restaurant = item('Restaurant');
      final evaluation = await service.evaluate(
        scenario: restaurant,
        profile: ScenarioConversationProfiles.forScenario(restaurant),
        levelLabel: 'B1 Intermediate',
        levelCode: 'B1',
        messages: [
          user('I want a table for two people tonight please near the window.'),
          user('Could we also see the menu and order drinks together please?'),
        ],
      );
      expect(
        evaluation.corrections
            .where((c) => c.kind == EvaluationFindingKind.grammar)
            .any((c) => c.originalText.toLowerCase().contains('i want')),
        isFalse,
      );
      expect(
        evaluation.corrections.any((c) => c.kind == EvaluationFindingKind.style),
        isTrue,
      );
    });
  });

  group('scenario-specific suggestions', () {
    for (final title in [
      'Restaurant',
      'Job interview',
      'Travel',
      'Shopping',
      'Daily conversations',
      'Meeting new people',
    ]) {
      test('$title returns scenario practice phrases', () async {
        final scenario = item(title);
        final evaluation = await service.evaluate(
          scenario: scenario,
          profile: ScenarioConversationProfiles.forScenario(scenario),
          levelLabel: 'B1 Intermediate',
          levelCode: 'B1',
          messages: [
            user('Hello, I can talk a little about this topic with you today.'),
          ],
        );
        expect(evaluation.suggestedPhrases, isNotEmpty);
        expect(evaluation.suggestedPhrases.length, lessThanOrEqualTo(3));
      });
    }
  });

  group('persistence of partial evaluation', () {
    test('saves and reloads status without regenerating scores', () async {
      final career = item('Job interview');
      final evaluation = await service.evaluate(
        scenario: career,
        profile: ScenarioConversationProfiles.forScenario(career),
        levelLabel: 'B1 Intermediate',
        levelCode: 'B1',
        messages: [
          user(
            'In my previous role I was responsible for training new team members.',
          ),
        ],
      );
      final map = FirestorePractiseSessionService.evaluationToMap(evaluation)
        ..remove('evaluatedAt');
      final restored = FirestorePractiseSessionService.evaluationFromMap(
        data: map,
        scenario: career,
      );
      expect(restored.status, evaluation.status);
      expect(restored.overallScore, evaluation.overallScore);
      expect(
        restored.categoryScores.map((c) => c.score).toList(),
        evaluation.categoryScores.map((c) => c.score).toList(),
      );
      expect(restored.coachFeedback, evaluation.coachFeedback);
    });
  });
}
