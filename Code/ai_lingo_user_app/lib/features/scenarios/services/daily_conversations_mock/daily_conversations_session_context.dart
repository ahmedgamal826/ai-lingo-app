import '../smart_mock_shared/smart_mock_dialogue.dart';
import 'daily_conversations_entities.dart';
import 'daily_conversations_intents.dart';

enum DailyConversationsAwaiting { none, moodDetail, hobbyDetail, planDetail }

class DailyConversationsSessionContext {
  DailyConversationsAwaiting awaiting = DailyConversationsAwaiting.none;
  DailyConversationsIntent? lastIntent;
  String? currentQuestionHint;

  /// Question the AI just asked that expects a short contextual answer.
  SmartMockPendingQuestion? pendingQuestion;

  /// Pending question resolved by the latest affirmation / rejection.
  SmartMockPendingQuestion? lastResolvedPending;

  SmartMockPolarity lastPolarity = SmartMockPolarity.none;

  final List<String> moods = [];
  final List<String> hobbies = [];
  final List<String> routines = [];
  final List<String> plans = [];
  final List<String> foodMentions = [];
  final List<String> weatherMentions = [];
  final Set<String> askedQuestionIds = {};
  int turnCount = 0;

  String? get mood => moods.isEmpty ? null : moods.last;

  void setPending(SmartMockPendingQuestion question) {
    pendingQuestion = question;
  }

  void clearPending() {
    pendingQuestion = null;
  }

  void applyTurn({
    required DailyConversationsIntent intent,
    required DailyConversationsEntities entities,
    required String rawMessage,
  }) {
    turnCount++;
    lastIntent = intent;
    if (intent == DailyConversationsIntent.unknown ||
        intent == DailyConversationsIntent.clarification ||
        intent == DailyConversationsIntent.greeting ||
        intent == DailyConversationsIntent.gratitude) {
      return;
    }

    if (entities.mood != null) _add(moods, entities.mood!);
    for (final value in entities.hobbies) {
      _add(hobbies, value);
    }
    for (final value in entities.routines) {
      _add(routines, value);
    }
    for (final value in entities.plans) {
      _add(plans, value);
    }
    for (final value in entities.foodMentions) {
      _add(foodMentions, value);
    }
    if (entities.weatherMention != null) {
      _add(weatherMentions, entities.weatherMention!);
    }

    switch (intent) {
      case DailyConversationsIntent.affirmation:
      case DailyConversationsIntent.rejection:
        lastResolvedPending = pendingQuestion;
        lastPolarity = SmartMockDialogue.polarityOf(rawMessage);
        pendingQuestion = null;
      case DailyConversationsIntent.wellbeing:
      case DailyConversationsIntent.feelings:
        awaiting = DailyConversationsAwaiting.moodDetail;
        _clearResolvedPolarity();
      case DailyConversationsIntent.hobbies:
        awaiting = DailyConversationsAwaiting.hobbyDetail;
        _clearResolvedPolarity();
      case DailyConversationsIntent.plans:
      case DailyConversationsIntent.invitations:
        awaiting = DailyConversationsAwaiting.planDetail;
        _clearResolvedPolarity();
      case DailyConversationsIntent.dailyRoutine:
      case DailyConversationsIntent.workStudy:
      case DailyConversationsIntent.weather:
      case DailyConversationsIntent.food:
      case DailyConversationsIntent.family:
      case DailyConversationsIntent.opinions:
        awaiting = DailyConversationsAwaiting.none;
        _clearResolvedPolarity();
      case DailyConversationsIntent.greeting:
      case DailyConversationsIntent.gratitude:
      case DailyConversationsIntent.clarification:
      case DailyConversationsIntent.unknown:
        break;
    }
  }

  void _clearResolvedPolarity() {
    lastResolvedPending = null;
    lastPolarity = SmartMockPolarity.none;
  }

  void _add(List<String> target, String value) {
    if (value.isNotEmpty && !target.contains(value)) target.add(value);
  }
}
