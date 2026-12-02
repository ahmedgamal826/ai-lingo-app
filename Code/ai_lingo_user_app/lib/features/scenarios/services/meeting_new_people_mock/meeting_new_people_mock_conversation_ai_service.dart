import '../../models/conversation_models.dart';
import '../../models/scenario_models.dart';
import '../smart_mock_shared/scenario_smart_mock_ai_service.dart';
import 'meeting_new_people_entity_extractor.dart';
import 'meeting_new_people_intent_detector.dart';
import 'meeting_new_people_response_generator.dart';
import 'meeting_new_people_session_context.dart';

class MeetingNewPeopleMockConversationAiService
    extends ScenarioSmartMockAiService {
  MeetingNewPeopleMockConversationAiService({
    this.latency = const Duration(milliseconds: 350),
    MeetingNewPeopleEntityExtractor? extractor,
    MeetingNewPeopleIntentDetector? detector,
    MeetingNewPeopleResponseGenerator? generator,
  }) : _extractor = extractor ?? const MeetingNewPeopleEntityExtractor(),
       _detector = detector ?? const MeetingNewPeopleIntentDetector(),
       _generator = generator ?? const MeetingNewPeopleResponseGenerator();

  final Duration latency;
  final MeetingNewPeopleEntityExtractor _extractor;
  final MeetingNewPeopleIntentDetector _detector;
  final MeetingNewPeopleResponseGenerator _generator;
  MeetingNewPeopleSessionContext _context =
      MeetingNewPeopleSessionContext();
  int _replySeq = 0;

  MeetingNewPeopleSessionContext get sessionContext => _context;

  @override
  PartnerAvailability get availability => PartnerAvailability.demo;

  @override
  void resetSession() {
    _context = MeetingNewPeopleSessionContext();
  }

  String _nextId(String prefix) {
    _replySeq++;
    return '$prefix-${DateTime.now().microsecondsSinceEpoch}-$_replySeq';
  }

  @override
  void hydrateFromHistory(List<ConversationMessage> history) {
    resetSession();
    for (final message in history) {
      if (!message.isUser) continue;
      final entities = _extractor.extract(message.text);
      final intent = _detector.detect(
        rawMessage: message.text,
        entities: entities,
        context: _context,
      );
      _context.applyTurn(
        intent: intent,
        entities: entities,
        rawMessage: message.text,
      );
    }
  }

  @override
  Future<ConversationMessage> createOpeningMessage({
    required ScenarioItem scenario,
    required ScenarioConversationProfile profile,
    String? levelLabel,
  }) async {
    await Future<void>.delayed(latency);
    return ConversationMessage(
      id: _nextId('ai-open-meeting-new-people'),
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
    await Future<void>.delayed(latency);
    final entities = _extractor.extract(userMessage);
    final intent = _detector.detect(
      rawMessage: userMessage,
      entities: entities,
      context: _context,
    );
    _context.applyTurn(
      intent: intent,
      entities: entities,
      rawMessage: userMessage,
    );
    final text = _generator.generate(
      intent: intent,
      entities: entities,
      context: _context,
      profile: profile,
      levelLabel: levelLabel ?? profile.levelLabel,
    );
    return ConversationMessage(
      id: _nextId('ai-meeting-new-people'),
      sender: MessageSender.ai,
      text: text,
      createdAt: DateTime.now(),
      source: 'mock',
    );
  }
}
