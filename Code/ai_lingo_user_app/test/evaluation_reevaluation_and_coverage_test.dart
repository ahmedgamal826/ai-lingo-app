import 'package:ai_lingo_user_app/core/constants/app_assets.dart';
import 'package:ai_lingo_user_app/features/scenarios/data/scenario_conversation_profiles.dart';
import 'package:ai_lingo_user_app/features/scenarios/models/conversation_models.dart';
import 'package:ai_lingo_user_app/features/scenarios/models/practise_session_models.dart';
import 'package:ai_lingo_user_app/features/scenarios/models/scenario_models.dart';
import 'package:ai_lingo_user_app/features/scenarios/services/conversation_ai_service.dart';
import 'package:ai_lingo_user_app/features/scenarios/services/evaluation_spelling_support.dart';
import 'package:ai_lingo_user_app/features/scenarios/services/mock_conversation_evaluation_service.dart';
import 'package:ai_lingo_user_app/features/scenarios/services/practise_session_service.dart';
import 'package:ai_lingo_user_app/features/scenarios/viewmodels/conversation_cubit.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final service = MockConversationEvaluationService(latency: Duration.zero);

  ConversationMessage user(String text, {required String id}) =>
      ConversationMessage(
        id: id,
        sender: MessageSender.user,
        text: text,
        createdAt: DateTime.now(),
      );

  ConversationMessage ai(String text) => ConversationMessage(
        id: 'ai-${text.hashCode}',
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

  group('grammar coverage', () {
    test('I goes to work every day', () async {
      final evaluation = await evaluate('Daily Conversations', [
        ai('How is your routine?'),
        user('I goes to work every day.', id: 'g1'),
        user('I usually start early in the morning.', id: 'g2'),
      ]);
      final hit = evaluation.corrections.where(
        (c) => c.ruleId == 'grammar:subject_verb_agreement_i',
      );
      expect(hit, isNotEmpty);
      expect(hit.first.correctedText.toLowerCase(), contains('i go'));
    });

    test('She don\'t like coffee', () async {
      final evaluation = await evaluate('Daily Conversations', [
        ai('What do you drink?'),
        user("She don't like coffee.", id: 'g3'),
        user('I prefer tea in the morning.', id: 'g4'),
      ]);
      final hit = evaluation.corrections.where(
        (c) => c.ruleId == 'grammar:third_person_doesnt',
      );
      expect(hit, isNotEmpty);
      expect(hit.first.correctedText.toLowerCase(), contains("doesn't"));
    });

    test('I am work in a company', () async {
      final evaluation = await evaluate('Job Interview', [
        ai('Tell me about yourself.'),
        user('I am work in a company.', id: 'g5'),
        user('I have two years of relevant experience.', id: 'g6'),
      ]);
      final hit = evaluation.corrections.where(
        (c) => c.ruleId == 'grammar:am_bare_verb',
      );
      expect(hit, isNotEmpty);
      expect(hit.first.correctedText.toLowerCase(), contains('i work'));
    });
  });

  group('spelling coverage', () {
    test('softwre deveper full sentence', () {
      final result = EvaluationSpellingSupport.fixSentence(
        'I am a softwre deveper.',
        'job interview',
      );
      expect(result?.correctedText, 'I am a software developer.');
    });

    test('resturant spelling', () async {
      final evaluation = await evaluate('Travel', [
        ai('Where do you want to go?'),
        user('I want to visit the resturant near the hotel.', id: 's1'),
        user('Tomorrow I will take the metro.', id: 's2'),
      ]);
      final spelling = evaluation.corrections.where(
        (c) => c.kind == EvaluationFindingKind.spelling,
      );
      expect(spelling, isNotEmpty);
      expect(
        spelling.first.correctedText.toLowerCase(),
        contains('restaurant'),
      );
    });

    test('fried is not rewritten to friend', () {
      final result = EvaluationSpellingSupport.fixSentence(
        'I want fried chicken',
        'restaurant',
      );
      expect(result, isNull);
    });

    test('freind becomes friend via known typo', () {
      final result = EvaluationSpellingSupport.fixSentence(
        'He is my freind',
        'meeting new people',
      );
      expect(result?.correctedText, 'He is my friend');
    });
  });

  group('valid sentences are not invented as grammar errors', () {
    test('I want fish stays grammar-valid (style optional)', () async {
      final evaluation = await evaluate('Restaurant', [
        ai('What would you like?'),
        user('I want fish', id: 'v1'),
        user('A table for two people tomorrow at 7 PM please', id: 'v2'),
      ]);
      expect(
        evaluation.corrections.any(
          (c) =>
              c.kind == EvaluationFindingKind.grammar &&
              c.originalText.toLowerCase() == 'i want fish',
        ),
        isFalse,
      );
    });

    test('Do you have a menu stays clean', () async {
      final evaluation = await evaluate('Restaurant', [
        ai('Welcome!'),
        user('Do you have a menu?', id: 'v3'),
        user("I'd like a table for two.", id: 'v4'),
      ]);
      expect(
        evaluation.corrections.any(
          (c) => c.originalText.contains('Do you have a menu'),
        ),
        isFalse,
      );
    });

    test('Nice to meet you stays clean', () async {
      final evaluation = await evaluate('Meeting New People', [
        ai('Hello!'),
        user('Nice to meet you.', id: 'v5'),
        user('I enjoy football and music.', id: 'v6'),
      ]);
      expect(
        evaluation.corrections.any(
          (c) => c.originalText.contains('Nice to meet you'),
        ),
        isFalse,
      );
    });
  });

  group('multiple messages produce multiple cards', () {
    test('two grammar mistakes on different turns both appear', () async {
      final evaluation = await evaluate('Daily Conversations', [
        ai('Tell me about your day.'),
        user('I goes to work every day.', id: 'm1'),
        user("She don't like coffee at all.", id: 'm2'),
        user('I usually finish late.', id: 'm3'),
      ]);
      expect(
        evaluation.corrections.any(
          (c) => c.ruleId == 'grammar:subject_verb_agreement_i',
        ),
        isTrue,
      );
      expect(
        evaluation.corrections.any(
          (c) => c.ruleId == 'grammar:third_person_doesnt',
        ),
        isTrue,
      );
    });
  });

  group('re-evaluation lifecycle', () {
    test('new messages after continue force a fresh evaluation', () async {
      final store = FakePractiseSessionService();
      final aiService = _AckAi();
      final cubit = ConversationCubit(
        scenario: item('Restaurant'),
        levelLabel: 'B1 Intermediate',
        levelCode: 'B1',
        resumeLatestInProgress: false,
        aiService: aiService,
        evaluationService: service,
        practiseSessionService: store,
      );
      await cubit.stream.firstWhere(
        (s) => s.messages.isNotEmpty && !s.isAiTyping,
      );

      await cubit.sendMessage('I would like a table for two people tonight');
      await cubit.sendMessage(
        'Tomorrow evening at eight would be perfect for us',
      );
      final first = await cubit.endAndEvaluate();
      expect(first, isNotNull);
      final firstIds = List<String>.from(first!.analyzedMessageIds);
      expect(firstIds, isNotEmpty);

      // Simulate Continue Learning: reopen + clear evaluation + keep messages.
      final sessionId = cubit.state.sessionId;
      final priorMessages = List<ConversationMessage>.from(cubit.state.messages);
      await store.reopenSession(sessionId: sessionId);
      await cubit.close();

      final continued = ConversationCubit(
        scenario: item('Restaurant'),
        levelLabel: 'B1 Intermediate',
        levelCode: 'B1',
        resumeSessionId: sessionId,
        launchMode: PracticeLaunchMode.continueSession,
        seedMessages: priorMessages,
        resumeLatestInProgress: false,
        aiService: aiService,
        evaluationService: service,
        practiseSessionService: store,
      );
      await continued.stream.firstWhere(
        (s) => s.messages.isNotEmpty && !s.isRestoring && !s.isAiTyping,
      );
      expect(continued.state.evaluation, isNull);
      expect(continued.state.canEvaluate, isTrue);

      await continued.sendMessage('I goes to the restaurant every week.');
      expect(continued.state.canEvaluate, isTrue);

      final second = await continued.endAndEvaluate();
      expect(second, isNotNull);
      expect(second!.analyzedMessageIds.length, greaterThan(firstIds.length));
      expect(
        second.corrections.any(
          (c) => c.ruleId == 'grammar:subject_verb_agreement_i',
        ),
        isTrue,
      );
      await continued.close();
    });
  });

  group('scenario smoke coverage', () {
    final scenarios = [
      'Restaurant',
      'Job Interview',
      'Travel',
      'Shopping',
      'Daily Conversations',
      'Meeting New People',
    ];

    for (final title in scenarios) {
      test('$title evaluates without inventing fried→friend', () async {
        final evaluation = await evaluate(title, [
          ai('Hello'),
          user('I want fried chicken please', id: '$title-1'),
          user('I usually go there on weekends', id: '$title-2'),
        ]);
        expect(
          evaluation.corrections.any(
            (c) =>
                c.kind == EvaluationFindingKind.spelling &&
                c.correctedText.toLowerCase().contains('friend chicken'),
          ),
          isFalse,
        );
        expect(evaluation.analyzedMessageIds, isNotEmpty);
      });
    }
  });
}

class _AckAi implements ConversationAiService {
  var _n = 0;

  @override
  PartnerAvailability get availability => PartnerAvailability.demo;

  @override
  Future<ConversationMessage> createOpeningMessage({
    required ScenarioItem scenario,
    required ScenarioConversationProfile profile,
    String? levelLabel,
  }) async {
    return ConversationMessage(
      id: 'open-$_n',
      sender: MessageSender.ai,
      text: 'Welcome. How can I help?',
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
    _n += 1;
    return ConversationMessage(
      id: 'reply-$_n',
      sender: MessageSender.ai,
      text: 'Thanks. Tell me a bit more.',
      createdAt: DateTime.now(),
      source: 'mock',
    );
  }
}
