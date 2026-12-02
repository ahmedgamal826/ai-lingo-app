import 'package:ai_lingo_user_app/core/constants/app_assets.dart';
import 'package:ai_lingo_user_app/features/scenarios/data/scenario_conversation_profiles.dart';
import 'package:ai_lingo_user_app/features/scenarios/models/conversation_models.dart';
import 'package:ai_lingo_user_app/features/scenarios/models/scenario_models.dart';
import 'package:ai_lingo_user_app/features/scenarios/services/mock_conversation_evaluation_service.dart';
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

  Future<ConversationEvaluation> evaluate(
    String title,
    List<ConversationMessage> messages, {
    String? levelCode = 'B1',
    String levelLabel = 'B1 Intermediate',
  }) {
    final scenario = item(title);
    return service.evaluate(
      scenario: scenario,
      profile: ScenarioConversationProfiles.forScenario(scenario),
      levelLabel: levelLabel,
      levelCode: levelCode,
      messages: messages,
    );
  }

  group('evidence quality filters', () {
    test('empty and punctuation-only messages are ignored', () async {
      final evaluation = await evaluate('Restaurant', [
        ai('Hello'),
        user('   '),
        user('???'),
        user('!!!'),
      ]);
      expect(evaluation.status, EvaluationStatus.insufficientData);
      expect(evaluation.overallScore, isNull);
    });

    test('random characters are treated as gibberish', () async {
      expect(
        MockConversationEvaluationService.isGibberish('rtyryxz'),
        isTrue,
      );
      final evaluation = await evaluate('Travel', [
        ai('Where to?'),
        user('rtyryxz'),
      ]);
      expect(evaluation.status, EvaluationStatus.insufficientData);
    });

    test('AI messages never contribute scoring evidence', () async {
      final evaluation = await evaluate('Shopping', [
        ai(
          'We have many sizes and prices available for every color and discount today.',
        ),
        user('Hi'),
      ]);
      expect(evaluation.status, EvaluationStatus.insufficientData);
    });

    test('duplicate user texts are not double-counted', () async {
      final evaluation = await evaluate('Job interview', [
        ai('Tell me about yourself'),
        user('I work as a Flutter developer on mobile projects.', id: 'u1'),
        user('I work as a Flutter developer on mobile projects.', id: 'u2'),
      ]);
      expect(evaluation.status, isNot(EvaluationStatus.insufficientData));
      expect(evaluation.scoreFor('Conversation'), isNotNull);
    });
  });

  group('short vs long meaningful answers', () {
    test('short meaningful job interview answer is scoreable', () async {
      final evaluation = await evaluate('Job interview', [
        ai('Tell me about your experience'),
        user('I am a software developer.'),
      ]);
      expect(evaluation.status, isNot(EvaluationStatus.insufficientData));
      expect(evaluation.scoreFor('Conversation'), isNotNull);
      expect(evaluation.scoreFor('Grammar'), isNotNull);
      expect(
        evaluation.coachFeedback.toLowerCase(),
        isNot(contains('not enough of your own writing yet to judge')),
      );
    });

    test('longer meaningful job interview answer gets overall when ready',
        () async {
      final evaluation = await evaluate('Job interview', [
        ai('Tell me about yourself'),
        user(
          'I previously worked as a Flutter developer and led small team projects.',
        ),
        user(
          'My main responsibilities included building mobile apps and mentoring juniors.',
        ),
      ]);
      expect(evaluation.status, isNot(EvaluationStatus.insufficientData));
      expect(evaluation.availableCategoryCount, greaterThanOrEqualTo(2));
      expect(evaluation.overallScore, isNotNull);
      expect(evaluation.hasSufficientEvidence, isTrue);
    });

    test('skills and developer stems count as career topic evidence', () async {
      expect(
        MockConversationEvaluationService.isGreetingOnly(
          'yes',
          scenarioKey: 'job interview',
        ),
        isFalse,
      );
      final evaluation = await evaluate('Job interview', [
        ai('What are your strengths?'),
        user('My strengths are teamwork and communication skills.'),
      ]);
      expect(evaluation.scoreFor('Conversation'), isNotNull);
    });
  });

  group('scenario-specific criteria', () {
    test('Restaurant scores topical ordering language', () async {
      final evaluation = await evaluate('Restaurant', [
        ai('Welcome'),
        user('I would like to order the chicken pasta please.'),
        user('Could we also see the dessert menu?'),
      ]);
      expect(evaluation.status, isNot(EvaluationStatus.insufficientData));
      expect(evaluation.scoreFor('Conversation'), isNotNull);
      expect(
        evaluation.suggestedPhrases.any((p) => p.toLowerCase().contains('bill')),
        isTrue,
      );
    });

    test('Travel scores directions language', () async {
      final evaluation = await evaluate('Travel', [
        ai('Need help?'),
        user('I need directions to the metro station near the hotel.'),
      ]);
      expect(evaluation.scoreFor('Conversation'), isNotNull);
    });

    test('Shopping scores product questions', () async {
      final evaluation = await evaluate('Shopping', [
        ai('Looking for something?'),
        user('Do you have this jacket in a smaller size and what is the price?'),
      ]);
      expect(evaluation.scoreFor('Conversation'), isNotNull);
    });

    test('Daily Conversations scores everyday chat', () async {
      final evaluation = await evaluate('Daily conversations', [
        ai('How was your weekend?'),
        user('My weekend was busy but I met friends for coffee.'),
      ]);
      expect(evaluation.scoreFor('Conversation'), isNotNull);
    });

    test('Meeting New People scores introductions', () async {
      final evaluation = await evaluate('Meeting new people', [
        ai('Nice to meet you'),
        user('Nice to meet you too. I work in design and love hiking.'),
      ]);
      expect(evaluation.scoreFor('Conversation'), isNotNull);
    });
  });

  group('CEFR-aware behavior', () {
    test('A2 does not emit style politeness findings', () async {
      final evaluation = await evaluate(
        'Restaurant',
        [
          user('I want a table for two people tonight please near the window.'),
          user('Could we also see the menu and order drinks together please?'),
        ],
        levelCode: 'A2',
        levelLabel: 'A2 Elementary',
      );
      expect(
        evaluation.corrections.any((c) => c.kind == EvaluationFindingKind.style),
        isFalse,
      );
      expect(evaluation.levelCode, 'A2');
    });

    test('B1 can include style politeness without lowering grammar', () async {
      final evaluation = await evaluate(
        'Restaurant',
        [
          user('I want a table for two people tonight please near the window.'),
          user('Could we also see the menu and order drinks together please?'),
        ],
        levelCode: 'B1',
      );
      final grammarBeforeStyleAware = evaluation.scoreFor('Grammar');
      expect(
        evaluation.corrections.any((c) => c.kind == EvaluationFindingKind.style),
        isTrue,
      );
      expect(
        evaluation.corrections
            .where((c) => c.kind == EvaluationFindingKind.grammar)
            .any((c) => c.originalText.toLowerCase().contains('i want')),
        isFalse,
      );
      expect(grammarBeforeStyleAware, isNotNull);
    });

    test('B2 resolves from advanced labels', () async {
      final evaluation = await evaluate(
        'Travel',
        [
          user('Could you show me the way to the airport bus and my hotel room?'),
        ],
        levelCode: null,
        levelLabel: 'Upper Intermediate Advanced',
      );
      // resolveLevelCode maps advanced/upper -> B2 when code missing.
      expect(
        MockConversationEvaluationService.resolveLevelCode(
          null,
          'Upper Intermediate Advanced',
        ),
        'B2',
      );
      expect(evaluation.levelCode, 'B2');
    });
  });

  group('insufficient remains for truly empty practice', () {
    test('greeting-only restaurant chat stays insufficient', () async {
      final evaluation = await evaluate('Restaurant', [
        ai('Hi'),
        user('Hi'),
        user('Thanks'),
        user('Ok'),
      ]);
      expect(evaluation.status, EvaluationStatus.insufficientData);
      expect(evaluation.overallScore, isNull);
      expect(evaluation.hasSufficientEvidence, isFalse);
    });
  });
}
