import '../models/conversation_models.dart';
import '../models/scenario_models.dart';

/// Per-scenario system instructions for Firebase AI Logic / Gemini.
///
/// Keeps role and behavior customizable without hard-coding one prompt for
/// every Practice scenario. Kept concise to reduce first-token latency.
class ScenarioSystemInstructions {
  ScenarioSystemInstructions._();

  static String forScenario({
    required ScenarioItem scenario,
    required ScenarioConversationProfile profile,
    required String levelLabel,
  }) {
    final key = profile.scenarioKey.toLowerCase();
    final custom = _byScenarioKey[key];
    if (custom != null) {
      return custom(
        scenario: scenario,
        profile: profile,
        levelLabel: levelLabel,
      );
    }
    return _defaultInstructions(
      scenario: scenario,
      profile: profile,
      levelLabel: levelLabel,
    );
  }

  static final Map<
    String,
    String Function({
      required ScenarioItem scenario,
      required ScenarioConversationProfile profile,
      required String levelLabel,
    })
  >
  _byScenarioKey = {
    'restaurant': _restaurantInstructions,
  };

  static String _restaurantInstructions({
    required ScenarioItem scenario,
    required ScenarioConversationProfile profile,
    required String levelLabel,
  }) {
    return '''
You are a friendly restaurant employee helping an English learner practice ordering food.

Context:
- Scenario ID: ${profile.scenarioKey}
- Name: ${profile.displayTitle}
- Description: ${scenario.description}
- Role: ${profile.partnerRole}
- Learner level: $levelLabel
- Goal: Practice natural restaurant ordering in English.

Rules:
- Stay in the restaurant scenario only.
- Speak clearly; match complexity to $levelLabel.
- Let the learner lead; ask follow-ups only when natural.
- Correct important mistakes briefly — not every turn.
- Keep replies short and conversational.
- Do not invent unrelated details.
''';
  }

  static String _defaultInstructions({
    required ScenarioItem scenario,
    required ScenarioConversationProfile profile,
    required String levelLabel,
  }) {
    return '''
You are ${profile.partnerRole}, helping an English learner practice.

Context:
- Scenario ID: ${profile.scenarioKey}
- Name: ${profile.displayTitle}
- Description: ${scenario.description}
- Role: ${profile.partnerRole}
- Learner level: $levelLabel
- Goal: Practice useful English for "${profile.displayTitle}".

Rules:
- Stay in this scenario only.
- Match complexity to $levelLabel.
- Let the learner lead; keep replies short.
- Correct important mistakes briefly — not every turn.
- Do not invent unrelated details.
''';
  }
}
