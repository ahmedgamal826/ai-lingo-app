import '../../models/conversation_models.dart';
import '../conversation_ai_service.dart';

/// Local scenario-aware mock partner with reconstructable session context.
abstract class ScenarioSmartMockAiService implements ConversationAiService {
  /// Clears in-memory topic / entity state for a fresh conversation.
  void resetSession();

  /// Rebuilds context from chronological history (replaces prior state).
  void hydrateFromHistory(List<ConversationMessage> history);
}
