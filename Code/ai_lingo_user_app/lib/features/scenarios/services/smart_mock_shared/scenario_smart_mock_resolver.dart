import '../../models/scenario_models.dart';
import '../daily_conversations_mock/daily_conversations_mock_conversation_ai_service.dart';
import '../job_interview_mock/job_interview_mock_conversation_ai_service.dart';
import '../meeting_new_people_mock/meeting_new_people_mock_conversation_ai_service.dart';
import '../restaurant_mock/restaurant_mock_conversation_ai_service.dart';
import '../shopping_mock/shopping_mock_conversation_ai_service.dart';
import '../travel_mock/travel_mock_conversation_ai_service.dart';
import 'scenario_smart_mock_ai_service.dart';

/// Resolves the dedicated Smart Mock partner for a practice scenario.
class ScenarioSmartMockResolver {
  ScenarioSmartMockResolver._();

  static ScenarioSmartMockAiService forScenario(ScenarioItem scenario) {
    final key = scenario.title.trim().toLowerCase();

    if (key.contains('restaurant')) {
      return RestaurantMockConversationAiService();
    }
    if (key.contains('job') || key.contains('interview') || key.contains('career')) {
      return JobInterviewMockConversationAiService();
    }
    if (key.contains('travel')) {
      return TravelMockConversationAiService();
    }
    if (key.contains('shop')) {
      return ShoppingMockConversationAiService();
    }
    if (key.contains('daily')) {
      return DailyConversationsMockConversationAiService();
    }
    if (key.contains('meeting') || key.contains('people') || key.contains('social')) {
      return MeetingNewPeopleMockConversationAiService();
    }

    // Safe default for unexpected titles — still scenario-aware daily chat.
    return DailyConversationsMockConversationAiService();
  }
}
