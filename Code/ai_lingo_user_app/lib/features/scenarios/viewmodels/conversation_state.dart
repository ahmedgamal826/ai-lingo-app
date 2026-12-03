import '../models/conversation_models.dart';
import '../models/scenario_models.dart';
import '../services/mock_conversation_evaluation_service.dart';

class ConversationState {
  const ConversationState({
    required this.scenario,
    required this.profile,
    required this.levelLabel,
    required this.levelCode,
    required this.sessionId,
    required this.messages,
    required this.status,
    required this.partnerAvailability,
    required this.currentHintIndex,
    required this.isSending,
    required this.isAiTyping,
    this.evaluation,
    this.errorMessage,
    this.persistenceWarning,
    this.isRestoredSession = false,
    this.isRestoring = false,
    this.canRetryRestore = false,
  });

  factory ConversationState.initial({
    required ScenarioItem scenario,
    required ScenarioConversationProfile profile,
    required String levelLabel,
    required String levelCode,
    required String sessionId,
    required PartnerAvailability partnerAvailability,
  }) {
    return ConversationState(
      scenario: scenario,
      profile: profile,
      levelLabel: levelLabel,
      levelCode: levelCode,
      sessionId: sessionId,
      messages: const [],
      status: ConversationStatus.ready,
      partnerAvailability: partnerAvailability,
      currentHintIndex: 0,
      isSending: false,
      isAiTyping: false,
      isRestoring: true,
    );
  }

  final ScenarioItem scenario;
  final ScenarioConversationProfile profile;
  final String levelLabel;
  final String levelCode;
  final String sessionId;
  final List<ConversationMessage> messages;
  final ConversationStatus status;
  final PartnerAvailability partnerAvailability;
  final int currentHintIndex;
  final bool isSending;
  final bool isAiTyping;
  final ConversationEvaluation? evaluation;
  final String? errorMessage;
  final String? persistenceWarning;
  final bool isRestoredSession;
  final bool isRestoring;
  final bool canRetryRestore;

  String get currentHint {
    if (profile.hints.isEmpty) return '';
    return profile.hints[currentHintIndex % profile.hints.length];
  }

  int get userMessageCount =>
      messages.where((message) => message.isUser).length;

  /// Sending requires a successful opening/restore (at least one message).
  bool get canSend =>
      !isRestoring &&
      !isSending &&
      !isAiTyping &&
      status != ConversationStatus.evaluating &&
      status != ConversationStatus.restoring &&
      status != ConversationStatus.error &&
      evaluation == null &&
      messages.isNotEmpty;

  bool get canEvaluate {
    if (isRestoring ||
        userMessageCount <= 0 ||
        isSending ||
        isAiTyping ||
        status == ConversationStatus.evaluating ||
        status == ConversationStatus.restoring) {
      return false;
    }
    // Need at least one real practice turn (not only hi/ok/thanks).
    final scenarioKey = profile.scenarioKey.trim().isNotEmpty
        ? profile.scenarioKey
        : scenario.title;
    final practice = MockConversationEvaluationService.practiceUserMessages(
      MockConversationEvaluationService.meaningfulUserMessages(messages),
      scenarioKey: scenarioKey,
    );
    if (practice.isEmpty) return false;

    // Allow a fresh evaluation when new messages were added after the last one.
    if (evaluation != null) {
      final currentIds = messages.map((m) => m.id).toList();
      return !evaluation!.coversExactMessageIds(currentIds);
    }
    return true;
  }

  bool get canRetryOpening =>
      status == ConversationStatus.error &&
      messages.isEmpty &&
      !isAiTyping &&
      !isSending &&
      !isRestoring;

  bool get isDemoPartner => partnerAvailability == PartnerAvailability.demo;

  ConversationState copyWith({
    ScenarioItem? scenario,
    ScenarioConversationProfile? profile,
    String? levelLabel,
    String? levelCode,
    String? sessionId,
    List<ConversationMessage>? messages,
    ConversationStatus? status,
    PartnerAvailability? partnerAvailability,
    int? currentHintIndex,
    bool? isSending,
    bool? isAiTyping,
    ConversationEvaluation? evaluation,
    String? errorMessage,
    String? persistenceWarning,
    bool? isRestoredSession,
    bool? isRestoring,
    bool? canRetryRestore,
    bool clearError = false,
    bool clearEvaluation = false,
    bool clearPersistenceWarning = false,
  }) {
    return ConversationState(
      scenario: scenario ?? this.scenario,
      profile: profile ?? this.profile,
      levelLabel: levelLabel ?? this.levelLabel,
      levelCode: levelCode ?? this.levelCode,
      sessionId: sessionId ?? this.sessionId,
      messages: messages ?? this.messages,
      status: status ?? this.status,
      partnerAvailability: partnerAvailability ?? this.partnerAvailability,
      currentHintIndex: currentHintIndex ?? this.currentHintIndex,
      isSending: isSending ?? this.isSending,
      isAiTyping: isAiTyping ?? this.isAiTyping,
      evaluation: clearEvaluation ? null : (evaluation ?? this.evaluation),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      persistenceWarning: clearPersistenceWarning
          ? null
          : (persistenceWarning ?? this.persistenceWarning),
      isRestoredSession: isRestoredSession ?? this.isRestoredSession,
      isRestoring: isRestoring ?? this.isRestoring,
      canRetryRestore: canRetryRestore ?? this.canRetryRestore,
    );
  }
}
