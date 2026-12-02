import 'package:ai_lingo_user_app/core/constants/app_assets.dart';
import 'package:ai_lingo_user_app/features/scenarios/data/scenario_conversation_profiles.dart';
import 'package:ai_lingo_user_app/features/scenarios/models/conversation_models.dart';
import 'package:ai_lingo_user_app/features/scenarios/models/scenario_models.dart';
import 'package:ai_lingo_user_app/features/scenarios/services/meeting_new_people_mock/meeting_new_people_entity_extractor.dart';
import 'package:ai_lingo_user_app/features/scenarios/services/meeting_new_people_mock/meeting_new_people_intent_detector.dart';
import 'package:ai_lingo_user_app/features/scenarios/services/meeting_new_people_mock/meeting_new_people_intents.dart';
import 'package:ai_lingo_user_app/features/scenarios/services/meeting_new_people_mock/meeting_new_people_mock_conversation_ai_service.dart';
import 'package:ai_lingo_user_app/features/scenarios/services/meeting_new_people_mock/meeting_new_people_session_context.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const scenario = ScenarioItem(
    title: 'Meeting New People',
    description: 'Start a real connection',
    meta: '8 min · Social',
    iconAsset: AppAssets.usersRoundIcon,
  );
  final profile = ScenarioConversationProfiles.forScenario(scenario);
  const extractor = MeetingNewPeopleEntityExtractor();
  const detector = MeetingNewPeopleIntentDetector();

  MeetingNewPeopleIntent intentOf(
    String message, [
    MeetingNewPeopleSessionContext? context,
  ]) {
    final entities = extractor.extract(message);
    return detector.detect(
      rawMessage: message,
      entities: entities,
      context: context ?? MeetingNewPeopleSessionContext(),
    );
  }

  test('gibberish clarifies without storing fake interests', () async {
    for (final input in ['hh', 'ggcv', 'bbhhv', '???']) {
      final service = MeetingNewPeopleMockConversationAiService(
        latency: Duration.zero,
      );
      final reply = await service.generateReply(
        scenario: scenario,
        profile: profile,
        history: const [],
        userMessage: input,
      );
      expect(reply.text, 'Could you tell me a little more about that?');
      expect(service.sessionContext.topic, MeetingNewPeopleTopic.none);
      expect(service.sessionContext.interests, isEmpty);
      expect(service.sessionContext.hobbies, isEmpty);
    }
  });

  test('detects an introduction and name share', () {
    expect(
      intentOf('Let me introduce myself. I am a student.'),
      MeetingNewPeopleIntent.introduction,
    );
    expect(intentOf('My name is Sara.'), MeetingNewPeopleIntent.nameShare);
  });

  test('short interest answer follows the current question', () async {
    final service = MeetingNewPeopleMockConversationAiService(
      latency: Duration.zero,
    );
    await service.generateReply(
      scenario: scenario,
      profile: profile,
      history: const [],
      userMessage: 'My name is Sara.',
    );
    final reply = await service.generateReply(
      scenario: scenario,
      profile: profile,
      history: const [],
      userMessage: 'Reading.',
    );
    expect(service.sessionContext.lastIntent, MeetingNewPeopleIntent.interests);
    expect(service.sessionContext.interests, contains('reading'));
    expect(reply.text.toLowerCase(), contains('reading'));
  });

  test('recognizes hobbies and work in friendly conversation', () async {
    expect(
      intentOf('My hobbies are photography and music.'),
      MeetingNewPeopleIntent.hobbies,
    );
    expect(intentOf('I work as a designer.'), MeetingNewPeopleIntent.work);

    final service = MeetingNewPeopleMockConversationAiService(
      latency: Duration.zero,
    );
    final reply = await service.generateReply(
      scenario: scenario,
      profile: profile,
      history: const [],
      userMessage: 'I work as a designer.',
    );
    expect(service.sessionContext.work, isNotEmpty);
    expect(reply.text.toLowerCase(), isNot(contains('salary')));
    expect(reply.text.toLowerCase(), isNot(contains('interview')));
  });

  test('understands imperfect work and friendship phrases', () {
    expect(intentOf('I work Flutter developer'), MeetingNewPeopleIntent.work);
    expect(
      intentOf('I looking for friends'),
      MeetingNewPeopleIntent.socialActivities,
    );
  });

  test('hydrateFromHistory restores social details', () {
    final service = MeetingNewPeopleMockConversationAiService(
      latency: Duration.zero,
    );
    service.hydrateFromHistory([
      ConversationMessage(
        id: 'user-1',
        sender: MessageSender.user,
        text: 'My name is Omar.',
        createdAt: DateTime(2026),
      ),
      ConversationMessage(
        id: 'user-2',
        sender: MessageSender.user,
        text: 'Reading.',
        createdAt: DateTime(2026, 1, 2),
      ),
      ConversationMessage(
        id: 'user-3',
        sender: MessageSender.user,
        text: 'I work as an engineer.',
        createdAt: DateTime(2026, 1, 3),
      ),
    ]);
    expect(service.sessionContext.name, 'omar');
    expect(service.sessionContext.interests, contains('reading'));
    expect(service.sessionContext.work, isNotEmpty);
  });

  test('A1 response is shorter and simpler than B1', () async {
    final a1 = MeetingNewPeopleMockConversationAiService(
      latency: Duration.zero,
    );
    final b1 = MeetingNewPeopleMockConversationAiService(
      latency: Duration.zero,
    );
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
}
