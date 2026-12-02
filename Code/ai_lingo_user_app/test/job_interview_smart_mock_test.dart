import 'package:ai_lingo_user_app/core/constants/app_assets.dart';
import 'package:ai_lingo_user_app/features/scenarios/data/scenario_conversation_profiles.dart';
import 'package:ai_lingo_user_app/features/scenarios/models/conversation_models.dart';
import 'package:ai_lingo_user_app/features/scenarios/models/scenario_models.dart';
import 'package:ai_lingo_user_app/features/scenarios/services/job_interview_mock/job_interview_entity_extractor.dart';
import 'package:ai_lingo_user_app/features/scenarios/services/job_interview_mock/job_interview_intent_detector.dart';
import 'package:ai_lingo_user_app/features/scenarios/services/job_interview_mock/job_interview_intents.dart';
import 'package:ai_lingo_user_app/features/scenarios/services/job_interview_mock/job_interview_mock_conversation_ai_service.dart';
import 'package:ai_lingo_user_app/features/scenarios/services/job_interview_mock/job_interview_session_context.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const scenario = ScenarioItem(
    title: 'Job Interview',
    description: 'Practice interview answers',
    meta: '10 min · Career',
    iconAsset: AppAssets.briefcaseBusiness,
  );
  final profile = ScenarioConversationProfiles.forScenario(scenario);
  const extractor = JobInterviewEntityExtractor();
  const detector = JobInterviewIntentDetector();

  JobInterviewIntent intentOf(
    String message, [
    JobInterviewSessionContext? context,
  ]) {
    final entities = extractor.extract(message);
    return detector.detect(
      rawMessage: message,
      entities: entities,
      context: context ?? JobInterviewSessionContext(),
    );
  }

  test(
    'low-signal input clarifies without advancing or storing skills',
    () async {
      for (final input in ['hh', 'ggcv', 'bbhhv', '???']) {
        final service = JobInterviewMockConversationAiService(
          latency: Duration.zero,
        );
        final reply = await service.generateReply(
          scenario: scenario,
          profile: profile,
          history: const [],
          userMessage: input,
        );
        expect(reply.text.toLowerCase(), contains('understand'), reason: input);
        expect(service.sessionContext.topic, JobInterviewTopic.none);
        expect(service.sessionContext.skills, isEmpty);
      }
    },
  );

  test(
    'experience extracts years and Flutter then asks about projects',
    () async {
      final service = JobInterviewMockConversationAiService(
        latency: Duration.zero,
      );
      final reply = await service.generateReply(
        scenario: scenario,
        profile: profile,
        history: const [],
        userMessage: 'I worked as a Flutter developer for two years',
      );
      expect(service.sessionContext.lastIntent, JobInterviewIntent.experience);
      expect(service.sessionContext.yearsExperience, 2);
      expect(service.sessionContext.skills, contains('flutter'));
      expect(
        reply.text.toLowerCase(),
        anyOf(contains('apps'), contains('projects'), contains('types')),
      );
    },
  );

  test('detects education, strengths, career goals, and salary', () {
    expect(
      intentOf('I studied computer science at university'),
      JobInterviewIntent.education,
    );
    expect(
      intentOf('My main strength is communication'),
      JobInterviewIntent.strengthsWeaknesses,
    );
    expect(
      intentOf('My career goal is to improve my technical knowledge'),
      JobInterviewIntent.careerGoals,
    );
    expect(intentOf('What is the salary range?'), JobInterviewIntent.salary);
  });

  test('understands imperfect work and job-search phrases', () {
    expect(intentOf('I work Flutter developer'), JobInterviewIntent.experience);
    expect(intentOf('I looking job developer'), JobInterviewIntent.experience);
  });

  test('understands short years answer when awaiting experience', () {
    final context = JobInterviewSessionContext()
      ..awaiting = JobInterviewAwaiting.yearsExperience;
    final entities = extractor.extract('Two years.');
    expect(entities.yearsExperience, 2);
    expect(
      detector.detect(
        rawMessage: 'Two years.',
        entities: entities,
        context: context,
      ),
      JobInterviewIntent.experience,
    );
  });

  test('detects a short greeting', () {
    expect(intentOf('Hello!'), JobInterviewIntent.greeting);
  });

  test('A1 response is shorter and simpler than B1', () async {
    final a1 = JobInterviewMockConversationAiService(latency: Duration.zero);
    final b1 = JobInterviewMockConversationAiService(latency: Duration.zero);
    final a1Reply = await a1.generateReply(
      scenario: scenario,
      profile: profile,
      history: const [],
      userMessage: 'Hello',
      levelLabel: 'A1 Beginner',
    );
    final b1Reply = await b1.generateReply(
      scenario: scenario,
      profile: profile,
      history: const [],
      userMessage: 'Hello',
      levelLabel: 'B1 Intermediate',
    );
    expect(a1Reply.text.length, lessThan(b1Reply.text.length));
    expect(a1Reply.text, isNot(equals(b1Reply.text)));
  });

  test('hydrateFromHistory restores years of experience', () {
    final service = JobInterviewMockConversationAiService(
      latency: Duration.zero,
    );
    service.hydrateFromHistory([
      ConversationMessage(
        id: 'user-1',
        sender: MessageSender.user,
        text: 'I worked as a Flutter developer for two years',
        createdAt: DateTime(2026),
      ),
    ]);
    expect(service.sessionContext.yearsExperience, 2);
    expect(service.sessionContext.skills, contains('flutter'));
  });
}
