import '../../models/conversation_models.dart';
import '../../models/scenario_models.dart';
import '../smart_mock_shared/scenario_smart_mock_ai_service.dart';
import 'restaurant_entity_extractor.dart';
import 'restaurant_intent_detector.dart';
import 'restaurant_response_generator.dart';
import 'restaurant_session_context.dart';

/// Scenario-aware local Restaurant partner used when Gemini is unavailable.
///
/// Uses lightweight intent/entity understanding and in-session context — not
/// a real LLM and not a fixed rotating reply bank.
class RestaurantMockConversationAiService extends ScenarioSmartMockAiService {
  RestaurantMockConversationAiService({
    this.latency = const Duration(milliseconds: 350),
    RestaurantEntityExtractor? extractor,
    RestaurantIntentDetector? detector,
    RestaurantResponseGenerator? generator,
  })  : _extractor = extractor ?? const RestaurantEntityExtractor(),
        _detector = detector ?? const RestaurantIntentDetector(),
        _generator = generator ?? const RestaurantResponseGenerator();

  final Duration latency;
  final RestaurantEntityExtractor _extractor;
  final RestaurantIntentDetector _detector;
  final RestaurantResponseGenerator _generator;
  RestaurantSessionContext _context = RestaurantSessionContext();
  int _replySeq = 0;

  /// In-session context for tests and debugging.
  RestaurantSessionContext get sessionContext => _context;

  String _nextReplyId(String prefix) {
    _replySeq += 1;
    return '$prefix-${DateTime.now().microsecondsSinceEpoch}-$_replySeq';
  }

  @override
  PartnerAvailability get availability => PartnerAvailability.demo;

  @override
  void resetSession() {
    _context = RestaurantSessionContext();
  }

  /// Rebuilds reservation/order context from saved chronological history.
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
    if (_context.hasCompleteReservationDraft) {
      _context.completeReservationAcknowledged = true;
      _context.practiceDisclaimerShown = true;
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
      id: _nextReplyId('ai-open-restaurant'),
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

    // Always AI partner — never reuse user sender for generated replies.
    return ConversationMessage(
      id: _nextReplyId('ai-restaurant'),
      sender: MessageSender.ai,
      text: text,
      createdAt: DateTime.now(),
      source: 'mock',
    );
  }
}
