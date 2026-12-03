import 'package:ai_lingo_user_app/core/constants/app_assets.dart';
import 'package:ai_lingo_user_app/features/scenarios/data/scenario_conversation_profiles.dart';
import 'package:ai_lingo_user_app/features/scenarios/models/conversation_models.dart';
import 'package:ai_lingo_user_app/features/scenarios/models/scenario_models.dart';
import 'package:ai_lingo_user_app/features/scenarios/services/evaluation_spelling_support.dart';
import 'package:ai_lingo_user_app/features/scenarios/services/mock_conversation_evaluation_service.dart';
import 'package:ai_lingo_user_app/features/scenarios/services/practise_session_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final service = MockConversationEvaluationService(latency: Duration.zero);

  ConversationMessage user(String text, {String id = 'u1'}) =>
      ConversationMessage(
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

  Future<ConversationEvaluation> evaluate(
    String title,
    List<ConversationMessage> messages, {
    String levelCode = 'B1',
  }) {
    final scenario = item(title);
    return service.evaluate(
      scenario: scenario,
      profile: ScenarioConversationProfiles.forScenario(scenario),
      levelLabel: '$levelCode Intermediate',
      levelCode: levelCode,
      messages: messages,
    );
  }

  group('spelling support', () {
    test('fixes softwre and deveper in full sentence', () {
      final result = EvaluationSpellingSupport.fixSentence(
        'I am a softwre deveper',
        'job interview',
      );
      expect(result, isNotNull);
      expect(result!.correctedText, 'I am a software developer');
      expect(result.replacements.length, 2);
    });
  });

  group('Job Interview corrections', () {
    test('shows spelling card and conversation score for misspelled developer',
        () async {
      final evaluation = await evaluate('Job interview', [
        ai('Tell me about yourself'),
        user('vff'),
        user('vkjj'),
        user('gdfg'),
        user('I am a softwre deveper', id: 'career-1'),
      ]);

      expect(evaluation.status, isNot(EvaluationStatus.insufficientData));
      expect(evaluation.corrections, isNotEmpty);
      final spelling = evaluation.corrections.firstWhere(
        (c) => c.kind == EvaluationFindingKind.spelling,
      );
      expect(spelling.originalText, 'I am a softwre deveper');
      expect(spelling.correctedText, 'I am a software developer');
      expect(spelling.sourceMessageId, 'career-1');
      expect(spelling.badgeLabel.toUpperCase(), contains('SPELLING'));
      expect(evaluation.scoreFor('Conversation'), isNotNull);
      expect(evaluation.scoreFor('Grammar'), isNotNull);
      expect(
        evaluation.strengthsSummary ?? '',
        isNot(contains('grammatically solid')),
      );
    });
  });

  group('scenario language examples', () {
    test('Restaurant missing to', () async {
      final evaluation = await evaluate('Restaurant', [
        user('I want book a table for two people tonight please.'),
      ]);
      expect(
        evaluation.corrections.any(
          (c) =>
              c.kind == EvaluationFindingKind.grammar &&
              c.correctedText.toLowerCase().contains('want to book'),
        ),
        isTrue,
      );
    });

    test('Restaurant was + base verb', () async {
      final evaluation = await evaluate('At a restaurant', [
        ai('What kind of dish do you want?'),
        user('4 people', id: 'party'),
        user('Could i seee the menu', id: 'menu'),
        user('i was eat meat', id: 'order'),
      ]);
      expect(evaluation.corrections, isNotEmpty);
      expect(
        evaluation.corrections.any(
          (c) =>
              c.kind == EvaluationFindingKind.grammar &&
              c.ruleId == 'grammar:was_were_ing' &&
              c.correctedText.toLowerCase().contains('was eating'),
        ),
        isTrue,
      );
      expect(evaluation.strengthsSummary, isNull);
    });

    test('Restaurant atin before time gets grammar card', () async {
      final evaluation = await evaluate('At a restaurant', [
        ai('Which day and time should I note?'),
        user('I want to book a table.', id: 'book'),
        user('Tomoow atin 8 PM.', id: 'time'),
      ]);
      expect(
        evaluation.corrections.any(
          (c) =>
              c.kind == EvaluationFindingKind.grammar &&
              c.ruleId == 'grammar:at_before_time' &&
              c.correctedText.toLowerCase().contains('at 8'),
        ),
        isTrue,
      );
      expect(
        evaluation.corrections.any(
          (c) =>
              c.kind == EvaluationFindingKind.spelling &&
              c.correctedText.toLowerCase().contains('tomorrow at 8'),
        ),
        isTrue,
      );
    });

    test('Travel missing to', () async {
      final evaluation = await evaluate('Travel', [
        user('I need book a hotel near the airport tomorrow morning.'),
      ]);
      expect(
        evaluation.corrections.any(
          (c) => c.correctedText.toLowerCase().contains('need to book'),
        ),
        isTrue,
      );
    });

    test('Shopping continuous form', () async {
      final evaluation = await evaluate('Shopping', [
        user('I looking for medium size jacket today please.'),
      ]);
      expect(
        evaluation.corrections.any(
          (c) => c.correctedText.toLowerCase().contains('am looking'),
        ),
        isTrue,
      );
    });

    test('Daily Conversations past tense', () async {
      final evaluation = await evaluate('Daily conversations', [
        user('Yesterday I go to work with my friends after coffee.'),
      ]);
      expect(
        evaluation.corrections.any(
          (c) => c.correctedText.toLowerCase().contains('i went'),
        ),
        isTrue,
      );
    });

    test('Meeting New People interested in', () async {
      final evaluation = await evaluate('Meeting new people', [
        user("I am interesting in football and music."),
      ]);
      expect(
        evaluation.corrections.any(
          (c) =>
              c.kind == EvaluationFindingKind.vocabulary &&
              c.correctedText.toLowerCase().contains('interested in'),
        ),
        isTrue,
      );
    });
  });

  group('persistence of spelling findings', () {
    test('save and reload preserves spelling correction', () async {
      final fake = FakePractiseSessionService();
      final career = item('Job interview');
      final evaluation = await evaluate('Job interview', [
        user('I am a softwre deveper', id: 'm1'),
      ]);
      await fake.createSession(
        sessionId: 's1',
        scenario: career,
        levelLabel: 'B1 Intermediate',
        levelCode: 'B1',
      );
      await fake.saveMessage(
        sessionId: 's1',
        message: user('I am a softwre deveper', id: 'm1'),
      );
      await fake.completeSession(sessionId: 's1', evaluation: evaluation);

      final saved = await fake.getSession('s1');
      final restored = FirestorePractiseSessionService.evaluationFromMap(
        data: saved!.evaluation!,
        scenario: career,
      );
      expect(
        restored.corrections.any((c) => c.kind == EvaluationFindingKind.spelling),
        isTrue,
      );
      expect(
        restored.corrections.first.correctedText,
        'I am a software developer',
      );
    });
  });
}
