import '../../models/conversation_models.dart';
import '../../models/scenario_models.dart';
import '../smart_mock_shared/scenario_smart_mock_ai_service.dart';
import 'daily_conversations_entity_extractor.dart';
import 'daily_conversations_intent_detector.dart';
import 'daily_conversations_response_generator.dart';
import 'daily_conversations_session_context.dart';

class DailyConversationsMockConversationAiService
    extends ScenarioSmartMockAiService {
  DailyConversationsMockConversationAiService({
    this.latency = const Duration(milliseconds: 350),
    DailyConversationsEntityExtractor? extractor,
    DailyConversationsIntentDetector? detector,
    DailyConversationsResponseGenerator? generator,
  }) : _extractor = extractor ?? const DailyConversationsEntityExtractor(),
       _detector = detector ?? const DailyConversationsIntentDetector(),
       _generator = generator ?? const DailyConversationsResponseGenerator();

  final Duration latency;
  final DailyConversationsEntityExtractor _extractor;
  final DailyConversationsIntentDetector _detector;
  final DailyConversationsResponseGenerator _generator;
  DailyConversationsSessionContext _context =
      DailyConversationsSessionContext();
  int _replySeq = 0;

  DailyConversationsSessionContext get sessionContext => _context;

  @override
  PartnerAvailability get availability => PartnerAvailability.demo;

  @override
  void resetSession() {
    _context = DailyConversationsSessionContext();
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
      id: _nextId('ai-open-daily-conversations'),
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
      id: _nextId('ai-daily-conversations'),
      sender: MessageSender.ai,
      text: text,
      createdAt: DateTime.now(),
      source: 'mock',
    );
  }
}
