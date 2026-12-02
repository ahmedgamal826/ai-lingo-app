import '../../models/conversation_models.dart';
import '../../models/scenario_models.dart';
import '../smart_mock_shared/scenario_smart_mock_ai_service.dart';
import 'shopping_entity_extractor.dart';
import 'shopping_intent_detector.dart';
import 'shopping_response_generator.dart';
import 'shopping_session_context.dart';

class ShoppingMockConversationAiService extends ScenarioSmartMockAiService {
  ShoppingMockConversationAiService({
    this.latency = const Duration(milliseconds: 350),
    ShoppingEntityExtractor? extractor,
    ShoppingIntentDetector? detector,
    ShoppingResponseGenerator? generator,
  }) : _extractor = extractor ?? const ShoppingEntityExtractor(),
       _detector = detector ?? const ShoppingIntentDetector(),
       _generator = generator ?? const ShoppingResponseGenerator();

  final Duration latency;
  final ShoppingEntityExtractor _extractor;
  final ShoppingIntentDetector _detector;
  final ShoppingResponseGenerator _generator;
  ShoppingSessionContext _context = ShoppingSessionContext();
  int _replySeq = 0;

  ShoppingSessionContext get sessionContext => _context;

  @override
  PartnerAvailability get availability => PartnerAvailability.demo;

  @override
  void resetSession() {
    _context = ShoppingSessionContext();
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
      id: _nextId('ai-open-shopping'),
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
      id: _nextId('ai-shopping'),
      sender: MessageSender.ai,
      text: text,
      createdAt: DateTime.now(),
      source: 'mock',
    );
  }
}
