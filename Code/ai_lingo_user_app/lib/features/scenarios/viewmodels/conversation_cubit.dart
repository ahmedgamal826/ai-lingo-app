import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/services/firestore_service.dart';
import '../../notifications/services/admin_activity_notifications_service.dart';
import '../data/scenario_conversation_profiles.dart';
import '../models/conversation_models.dart';
import '../models/practise_session_models.dart';
import '../models/scenario_models.dart';
import '../services/conversation_ai_exception.dart';
import '../services/conversation_ai_service.dart';
import '../services/conversation_evaluation_service.dart';
import '../services/gemini_conversation_ai_service.dart';
import '../services/mock_conversation_evaluation_service.dart';
import '../services/practise_session_service.dart';
import '../services/quota_fallback_conversation_ai_service.dart';
import '../services/smart_mock_shared/scenario_smart_mock_ai_service.dart';
import 'conversation_state.dart';

class ConversationCubit extends Cubit<ConversationState> {
  ConversationCubit({
    required ScenarioItem scenario,
    String? levelLabel,
    String? levelCode,
    ConversationAiService? aiService,
    ConversationEvaluationService? evaluationService,
    PractiseSessionService? practiseSessionService,
    String? sessionId,
    String? resumeSessionId,
    String? previousSessionId,
    List<ConversationMessage>? seedMessages,
    bool resumeLatestInProgress = true,
    PracticeLaunchMode launchMode = PracticeLaunchMode.autoResumeOrNew,
  }) : this._(
          scenario: scenario,
          profile: ScenarioConversationProfiles.forScenario(scenario),
          levelLabel: levelLabel,
          levelCode: levelCode,
          aiService: aiService ?? defaultAiServiceFor(scenario),
          evaluationService:
              evaluationService ?? MockConversationEvaluationService(),
          practiseSessionService:
              practiseSessionService ?? defaultPractiseService(),
          sessionId: sessionId ??
              resumeSessionId ??
              'session-${DateTime.now().microsecondsSinceEpoch}',
          resumeSessionId: resumeSessionId,
          previousSessionId: previousSessionId,
          seedMessages: seedMessages,
          resumeLatestInProgress: resumeLatestInProgress,
          launchMode: launchMode,
          autoBootstrap: true,
        );

  ConversationCubit._({
    required ScenarioItem scenario,
    required ScenarioConversationProfile profile,
    required String? levelLabel,
    required String? levelCode,
    required this.aiService,
    required this.evaluationService,
    required this.practiseSessionService,
    required String sessionId,
    required this.resumeSessionId,
    required this.previousSessionId,
    required this.seedMessages,
    required this.resumeLatestInProgress,
    required this.launchMode,
    required bool autoBootstrap,
  }) : super(
          ConversationState.initial(
            scenario: scenario,
            profile: profile,
            levelLabel: (levelLabel != null && levelLabel.trim().isNotEmpty)
                ? levelLabel.trim()
                : profile.levelLabel,
            levelCode: (levelCode != null && levelCode.trim().isNotEmpty)
                ? levelCode.trim()
                : _inferLevelCode(
                    (levelLabel != null && levelLabel.trim().isNotEmpty)
                        ? levelLabel.trim()
                        : profile.levelLabel,
                  ),
            sessionId: sessionId,
            partnerAvailability: aiService.availability,
          ),
        ) {
    if (autoBootstrap) {
      _bootstrap();
    } else {
      // Tests skip bootstrap; clear the restoring gate immediately.
      emit(
        state.copyWith(
          isRestoring: false,
          status: ConversationStatus.ready,
        ),
      );
    }
  }

  /// Test / DI helper that skips automatic bootstrap.
  ConversationCubit.forTesting({
    required ScenarioItem scenario,
    String? levelLabel,
    String? levelCode,
    required ConversationAiService aiService,
    required ConversationEvaluationService evaluationService,
    PractiseSessionService? practiseSessionService,
    String? sessionId,
    String? resumeSessionId,
    String? previousSessionId,
    List<ConversationMessage>? seedMessages,
    bool resumeLatestInProgress = false,
    PracticeLaunchMode launchMode = PracticeLaunchMode.freshAttempt,
  }) : this._(
          scenario: scenario,
          profile: ScenarioConversationProfiles.forScenario(scenario),
          levelLabel: levelLabel,
          levelCode: levelCode,
          aiService: aiService,
          evaluationService: evaluationService,
          practiseSessionService:
              practiseSessionService ?? const NoOpPractiseSessionService(),
          sessionId: sessionId ?? 'test-session',
          resumeSessionId: resumeSessionId,
          previousSessionId: previousSessionId,
          seedMessages: seedMessages,
          resumeLatestInProgress: resumeLatestInProgress,
          launchMode: launchMode,
          autoBootstrap: false,
        );

  final ConversationAiService aiService;
  final ConversationEvaluationService evaluationService;
  final PractiseSessionService practiseSessionService;

  /// Exact practise document to restore (Continue Learning / linked retry).
  final String? resumeSessionId;

  /// Completed session this attempt continues from (Try Again).
  final String? previousSessionId;

  /// In-memory messages from the previous screen (Continue Learning fast path).
  final List<ConversationMessage>? seedMessages;

  /// When true and [resumeSessionId] is null, look up latest in-progress.
  final bool resumeLatestInProgress;

  /// Explicit launch mode for session creation / restoration.
  final PracticeLaunchMode launchMode;

  /// Temporary diagnostic mode: Gemini only, with no Smart Mock fallback.
  @visibleForTesting
  static ConversationAiService defaultAiServiceFor(ScenarioItem scenario) {
    return GeminiConversationAiService();
  }

  @visibleForTesting
  static PractiseSessionService defaultPractiseService() {
    try {
      if (FirestoreService.instance.isSignedIn) {
        return FirestorePractiseSessionService();
      }
    } catch (_) {
      // Fall through to no-op when Firebase is unavailable.
    }
    return const NoOpPractiseSessionService();
  }

  static String _inferLevelCode(String levelLabel) {
    final lower = levelLabel.toLowerCase();
    for (final code in ['a1', 'a2', 'b1', 'b2', 'c1', 'c2']) {
      if (lower.contains(code)) return code.toUpperCase();
    }
    if (lower.contains('beginner') || lower.contains('elementary')) {
      return 'A2';
    }
    if (lower.contains('advanced') || lower.contains('upper')) return 'B2';
    return 'B1';
  }

  bool _isSending = false;
  bool _isEvaluating = false;
  bool _isBootstrapping = false;
  bool _retryOpeningLocked = false;
  bool _openingCompleted = false;
  ConversationEvaluation? _pendingEvaluationSave;
  final Set<String> _persistedMessageIds = <String>{};

  Future<void> _bootstrap() async {
    if (_isBootstrapping || _openingCompleted || isClosed) return;
    _isBootstrapping = true;

    final seeds = _normalizedSeeds();
    final canPaintSeedsImmediately =
        launchMode == PracticeLaunchMode.continueSession && seeds.isNotEmpty;
    if (canPaintSeedsImmediately) {
      _emitRestoredConversation(
        sessionId: resumeSessionId?.trim().isNotEmpty == true
            ? resumeSessionId!.trim()
            : state.sessionId,
        messages: seeds,
        usingMockFallback: false,
        reopenForChat: true,
      );
    } else {
      emit(
        state.copyWith(
          isRestoring: true,
          status: ConversationStatus.restoring,
          isAiTyping: true,
          clearError: true,
          canRetryRestore: false,
        ),
      );
    }

    try {
      final restored = await _tryRestoreOrContinue();
      if (restored || isClosed) return;
      await _startFreshSession(linkedPreviousId: previousSessionId);
    } catch (error) {
      if (isClosed) return;
      if (state.messages.isNotEmpty &&
          launchMode == PracticeLaunchMode.continueSession) {
        // Keep seeded/restored chat visible; surface a soft warning only.
        emit(
          state.copyWith(
            isAiTyping: false,
            isRestoring: false,
            status: ConversationStatus.active,
            persistenceWarning: _restoreErrorMessage(error),
          ),
        );
        return;
      }
      emit(
        state.copyWith(
          isAiTyping: false,
          isRestoring: false,
          status: ConversationStatus.error,
          canRetryRestore: true,
          errorMessage: _restoreErrorMessage(error),
        ),
      );
    } finally {
      _isBootstrapping = false;
    }
  }

  Future<bool> _tryRestoreOrContinue() async {
    switch (launchMode) {
      case PracticeLaunchMode.freshAttempt:
        return false;
      case PracticeLaunchMode.continueSession:
        final targetId = resumeSessionId?.trim();
        if (targetId == null || targetId.isEmpty) {
          throw StateError('Continue Learning requires a sessionId.');
        }
        return _continueOrRestoreExact(targetId);
      case PracticeLaunchMode.autoResumeOrNew:
        if (resumeSessionId != null && resumeSessionId!.trim().isNotEmpty) {
          return _restoreExactSession(resumeSessionId!.trim());
        }
        if (!resumeLatestInProgress) return false;
        final latest = await practiseSessionService.findLatestInProgress(
          scenarioId:
              FirestorePractiseSessionService.scenarioIdFor(state.scenario),
        );
        if (latest == null) return false;
        return _applyRestoredRecord(latest);
    }
  }

  /// Continue Learning: keep the exact sessionId, never fork/copy messages.
  Future<bool> _continueOrRestoreExact(String sessionId) async {
    final seeds = _normalizedSeeds();
    if (seeds.isNotEmpty) {
      _emitRestoredConversation(
        sessionId: sessionId,
        messages: seeds,
        usingMockFallback: false,
        reopenForChat: true,
      );
    }

    late final PractiseSessionRecord? record;
    late final List<ConversationMessage> firestoreMessages;
    try {
      final loaded = await Future.wait<Object?>([
        practiseSessionService.getSession(sessionId),
        practiseSessionService.getMessages(sessionId),
      ]);
      record = loaded[0] as PractiseSessionRecord?;
      firestoreMessages = List<ConversationMessage>.from(
        loaded[1] as List<ConversationMessage>,
      );
    } catch (error) {
      if (seeds.isNotEmpty) {
        // Seeds already on screen — soft reopen in background if possible.
        await _softReopenIfNeeded(sessionId);
        return true;
      }
      throw _wrapMessageLoadError(error);
    }

    if (record == null) {
      if (seeds.isNotEmpty) return true;
      throw StateError('Practice session not found.');
    }
    if (record.scenarioId !=
        FirestorePractiseSessionService.scenarioIdFor(state.scenario)) {
      throw StateError('Session belongs to a different scenario.');
    }

    final messages =
        firestoreMessages.isNotEmpty ? firestoreMessages : seeds;
    if (messages.isEmpty) {
      throw StateError('No messages found for this practice session.');
    }

    _emitRestoredConversation(
      sessionId: record.sessionId,
      messages: messages,
      levelLabel: record.levelLabel,
      levelCode: record.levelCode,
      usingMockFallback: record.usingMockFallback,
      reopenForChat: true,
    );

    if (record.isCompleted) {
      await practiseSessionService.reopenSession(sessionId: record.sessionId);
    }
    return true;
  }

  Future<bool> _restoreExactSession(String sessionId) async {
    late final PractiseSessionRecord? record;
    late final List<ConversationMessage> messages;
    try {
      final loaded = await Future.wait<Object?>([
        practiseSessionService.getSession(sessionId),
        practiseSessionService.getMessages(sessionId),
      ]);
      record = loaded[0] as PractiseSessionRecord?;
      messages = List<ConversationMessage>.from(
        loaded[1] as List<ConversationMessage>,
      );
    } catch (error) {
      throw _wrapMessageLoadError(error);
    }

    if (record == null) {
      throw StateError('Practice session not found.');
    }
    if (record.scenarioId !=
        FirestorePractiseSessionService.scenarioIdFor(state.scenario)) {
      throw StateError('Session belongs to a different scenario.');
    }
    return _applyRestoredRecord(
      record,
      preloadedMessages: messages,
      allowCompleted: true,
    );
  }

  List<ConversationMessage> _normalizedSeeds() {
    final seeds = seedMessages;
    if (seeds == null || seeds.isEmpty) return const [];
    final sorted = List<ConversationMessage>.from(seeds)
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    return sorted;
  }

  void _emitRestoredConversation({
    required String sessionId,
    required List<ConversationMessage> messages,
    required bool usingMockFallback,
    required bool reopenForChat,
    String? levelLabel,
    String? levelCode,
  }) {
    for (final message in messages) {
      _persistedMessageIds.add(message.id);
    }
    _hydrateAiServices(
      messages: messages,
      usingMockFallback: usingMockFallback,
    );
    _openingCompleted = true;
    if (isClosed) return;
    emit(
      state.copyWith(
        sessionId: sessionId,
        levelLabel: (levelLabel != null && levelLabel.isNotEmpty)
            ? levelLabel
            : state.levelLabel,
        levelCode: (levelCode != null && levelCode.isNotEmpty)
            ? levelCode
            : state.levelCode,
        messages: messages,
        isAiTyping: false,
        isRestoring: false,
        status: ConversationStatus.active,
        clearEvaluation: reopenForChat,
        isRestoredSession: true,
        canRetryRestore: false,
        partnerAvailability: _partnerAvailabilityForSession(usingMockFallback),
      ),
    );
  }

  Future<void> _softReopenIfNeeded(String sessionId) async {
    try {
      final record = await practiseSessionService.getSession(sessionId);
      if (record != null && record.isCompleted) {
        await practiseSessionService.reopenSession(sessionId: sessionId);
      }
    } catch (_) {
      // Non-fatal: chat is already visible from seeds.
    }
  }

  Future<void> _startFreshSession({String? linkedPreviousId}) async {
    emit(
      state.copyWith(
        isRestoring: false,
        isAiTyping: true,
        status: ConversationStatus.active,
        clearError: true,
        canRetryRestore: false,
      ),
    );
    try {
      await practiseSessionService.createSession(
        sessionId: state.sessionId,
        scenario: state.scenario,
        levelLabel: state.levelLabel,
        levelCode: state.levelCode,
        previousSessionId: linkedPreviousId,
      );
    } catch (error) {
      if (isClosed) return;
      emit(
        state.copyWith(
          isAiTyping: false,
          isRestoring: false,
          status: ConversationStatus.error,
          canRetryRestore: true,
          errorMessage: _restoreErrorMessage(error),
        ),
      );
      return;
    }

    try {
      final opening = await aiService.createOpeningMessage(
        scenario: state.scenario,
        profile: state.profile,
        levelLabel: state.levelLabel,
      );
      if (isClosed) return;
      final openingMessage = _ensureAiMessage(opening);
      await _persistMessage(openingMessage);
      await _syncFallbackFlag();
      if (isClosed) return;
      _openingCompleted = true;
      emit(
        state.copyWith(
          messages: [openingMessage],
          isAiTyping: false,
          isRestoring: false,
          status: ConversationStatus.active,
          partnerAvailability: aiService.availability,
          clearError: true,
          canRetryRestore: false,
        ),
      );
    } catch (error) {
      if (isClosed) return;
      final markOffline = error is ConversationAiException &&
          (error.code == 'timeout' ||
              error.code == 'no_internet' ||
              error.code == 'app_check' ||
              error.code == 'permission_denied' ||
              error.code == 'api_not_enabled' ||
              error.code == 'model_unavailable' ||
              error.code == 'quota_exceeded' ||
              error.code == 'rate_limit');
      emit(
        state.copyWith(
          isAiTyping: false,
          isRestoring: false,
          status: ConversationStatus.error,
          canRetryRestore: true,
          partnerAvailability: markOffline
              ? PartnerAvailability.offline
              : state.partnerAvailability,
          errorMessage: _userFacingError(
            error,
            fallback: 'Could not start the conversation. Please try again.',
          ),
        ),
      );
    }
  }

  Future<bool> _applyRestoredRecord(
    PractiseSessionRecord record, {
    List<ConversationMessage>? preloadedMessages,
    bool allowCompleted = false,
    bool reopenForChat = false,
  }) async {
    if (!allowCompleted && !record.isInProgress) return false;

    List<ConversationMessage> savedMessages;
    if (preloadedMessages != null) {
      savedMessages = List<ConversationMessage>.from(preloadedMessages)
        ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    } else {
      try {
        savedMessages =
            await practiseSessionService.getMessages(record.sessionId);
      } catch (error) {
        throw _wrapMessageLoadError(error);
      }
    }

    // Truly empty in-progress session — treat as fresh opening on same id.
    if (savedMessages.isEmpty && record.isInProgress) {
      emit(state.copyWith(sessionId: record.sessionId));
      _hydrateAiServices(
        messages: const [],
        usingMockFallback: record.usingMockFallback,
      );
      return false;
    }

    final continueChat = reopenForChat || launchMode == PracticeLaunchMode.continueSession;
    if (continueChat) {
      _emitRestoredConversation(
        sessionId: record.sessionId,
        messages: savedMessages,
        levelLabel: record.levelLabel,
        levelCode: record.levelCode,
        usingMockFallback: record.usingMockFallback,
        reopenForChat: true,
      );
      return true;
    }

    for (final message in savedMessages) {
      _persistedMessageIds.add(message.id);
    }
    _hydrateAiServices(
      messages: savedMessages,
      usingMockFallback: record.usingMockFallback,
    );
    _openingCompleted = true;

    ConversationEvaluation? loadedEvaluation;
    var status = ConversationStatus.active;
    if (record.isCompleted && record.evaluation != null) {
      loadedEvaluation = FirestorePractiseSessionService.evaluationFromMap(
        data: record.evaluation!,
        scenario: state.scenario,
      );
      status = ConversationStatus.evaluated;
    }

    if (isClosed) return true;
    emit(
      state.copyWith(
        sessionId: record.sessionId,
        levelLabel: record.levelLabel.isNotEmpty
            ? record.levelLabel
            : state.levelLabel,
        levelCode:
            record.levelCode.isNotEmpty ? record.levelCode : state.levelCode,
        messages: savedMessages,
        isAiTyping: false,
        isRestoring: false,
        status: status,
        evaluation: loadedEvaluation,
        isRestoredSession: true,
        canRetryRestore: false,
        partnerAvailability: _partnerAvailabilityForSession(
          record.usingMockFallback,
        ),
      ),
    );
    return true;
  }

  PartnerAvailability _partnerAvailabilityForSession(bool usingMockFallback) {
    final service = aiService;
    if (service is QuotaFallbackConversationAiService && usingMockFallback) {
      return PartnerAvailability.demo;
    }
    return service.availability;
  }

  void _hydrateAiServices({
    required List<ConversationMessage> messages,
    required bool usingMockFallback,
  }) {
    final service = aiService;
    if (service is QuotaFallbackConversationAiService) {
      service.restoreFallbackActive(usingMockFallback);
      final fallback = service.fallback;
      if (fallback is ScenarioSmartMockAiService) {
        fallback.hydrateFromHistory(messages);
        if (usingMockFallback) {
          service.markFallbackHydrated();
        }
      }
    } else if (service is ScenarioSmartMockAiService) {
      service.hydrateFromHistory(messages);
    }
  }

  /// Retries opening or restore after a recoverable failure.
  Future<void> retryOpening() async {
    if ((!state.canRetryOpening && !state.canRetryRestore) ||
        _isBootstrapping ||
        _retryOpeningLocked ||
        _openingCompleted) {
      return;
    }
    _retryOpeningLocked = true;
    emit(
      state.copyWith(
        isAiTyping: true,
        isRestoring: true,
        clearError: true,
        status: ConversationStatus.restoring,
        partnerAvailability: aiService.availability,
        canRetryRestore: false,
      ),
    );
    try {
      _endAiSession();
      await _bootstrap();
    } finally {
      _retryOpeningLocked = false;
    }
  }

  Future<void> sendMessage(String rawText) async {
    final text = rawText.trim();
    if (text.isEmpty || !state.canSend || _isSending) return;
    final isFirstUserMessage = !state.messages.any((message) => message.isUser);
    _isSending = true;

    final userMessage = ConversationMessage(
      id: 'user-${DateTime.now().microsecondsSinceEpoch}',
      sender: MessageSender.user,
      text: text,
      createdAt: DateTime.now(),
    );

    final history = [...state.messages, userMessage];
    emit(
      state.copyWith(
        messages: history,
        isSending: true,
        isAiTyping: true,
        clearError: true,
        clearPersistenceWarning: true,
        status: ConversationStatus.active,
        currentHintIndex: state.currentHintIndex + 1,
      ),
    );

    await _persistMessage(userMessage);
    if (isFirstUserMessage) {
      // Never block the AI round-trip on admin activity logging.
      unawaited(
        AdminActivityNotificationsService()
            .recordAiChatStarted(
              sessionId: state.sessionId,
              scenarioName: state.scenario.title,
            )
            .catchError((_) {}),
      );
    }

    try {
      final reply = await aiService.generateReply(
        scenario: state.scenario,
        profile: state.profile,
        history: history,
        userMessage: text,
        levelLabel: state.levelLabel,
      );
      if (isClosed) return;
      final assistantReply = _ensureAiMessage(reply);
      emit(
        state.copyWith(
          messages: [...history, assistantReply],
          isSending: false,
          isAiTyping: false,
          partnerAvailability: aiService.availability,
          status: ConversationStatus.active,
        ),
      );
      await _persistMessage(assistantReply);
      await _syncFallbackFlag();
    } catch (error) {
      if (isClosed) return;
      final markOffline = error is ConversationAiException &&
          (error.code == 'timeout' ||
              error.code == 'no_internet' ||
              error.code == 'app_check' ||
              error.code == 'permission_denied' ||
              error.code == 'api_not_enabled' ||
              error.code == 'model_unavailable' ||
              error.code == 'quota_exceeded' ||
              error.code == 'rate_limit');
      emit(
        state.copyWith(
          isSending: false,
          isAiTyping: false,
          status: ConversationStatus.error,
          partnerAvailability: markOffline
              ? PartnerAvailability.offline
              : state.partnerAvailability,
          errorMessage: _userFacingError(
            error,
            fallback: 'Failed to get a reply. Your message was kept.',
          ),
        ),
      );
    } finally {
      _isSending = false;
    }
  }

  Future<ConversationEvaluation?> endAndEvaluate() async {
    final currentIds = state.messages.map((m) => m.id).toList();

    // Same completed attempt with an unchanged transcript → reuse in-memory.
    if (state.status == ConversationStatus.evaluated &&
        state.evaluation != null &&
        _pendingEvaluationSave == null &&
        state.evaluation!.coversExactMessageIds(currentIds)) {
      return state.evaluation;
    }

    final canRetrySave = _pendingEvaluationSave != null;
    final canReEvaluate = state.evaluation != null &&
        !state.evaluation!.coversExactMessageIds(currentIds) &&
        !state.isSending &&
        !state.isAiTyping &&
        state.status != ConversationStatus.evaluating &&
        state.status != ConversationStatus.restoring &&
        MockConversationEvaluationService.practiceUserMessages(
          MockConversationEvaluationService.meaningfulUserMessages(
            state.messages,
          ),
          scenarioKey: state.profile.scenarioKey.trim().isNotEmpty
              ? state.profile.scenarioKey
              : state.scenario.title,
        ).isNotEmpty;
    if ((!state.canEvaluate && !canRetrySave && !canReEvaluate) ||
        _isEvaluating) {
      return null;
    }
    _isEvaluating = true;
    emit(
      state.copyWith(status: ConversationStatus.evaluating, clearError: true),
    );

    try {
      if (_pendingEvaluationSave == null) {
        final existing =
            await practiseSessionService.getSession(state.sessionId);
        if (existing != null &&
            existing.isCompleted &&
            existing.evaluation != null) {
          final loaded = FirestorePractiseSessionService.evaluationFromMap(
            data: existing.evaluation!,
            scenario: state.scenario,
          );
          // Only reuse a saved evaluation when it analyzed the same messages.
          if (loaded.coversExactMessageIds(currentIds)) {
            if (isClosed) return null;
            emit(
              state.copyWith(
                status: ConversationStatus.evaluated,
                evaluation: loaded,
                clearPersistenceWarning: true,
              ),
            );
            return loaded;
          }
        }
      }

      final result = _pendingEvaluationSave ??
          await evaluationService.evaluate(
            scenario: state.scenario,
            profile: state.profile,
            levelLabel: state.levelLabel,
            levelCode: state.levelCode,
            messages: state.messages,
          );
      if (isClosed) return null;

      try {
        await practiseSessionService.completeSession(
          sessionId: state.sessionId,
          evaluation: result,
        );
        _pendingEvaluationSave = null;
      } catch (error) {
        _pendingEvaluationSave = result;
        emit(
          state.copyWith(
            status: ConversationStatus.active,
            errorMessage:
                'Evaluation is ready but saving failed. Tap End & evaluate to retry saving.',
            persistenceWarning: _persistenceErrorMessage(error),
          ),
        );
        return null;
      }

      emit(
        state.copyWith(
          status: ConversationStatus.evaluated,
          evaluation: result,
          clearPersistenceWarning: true,
        ),
      );
      return result;
    } catch (_) {
      if (isClosed) return null;
      emit(
        state.copyWith(
          status: ConversationStatus.active,
          errorMessage: 'Evaluation failed. You can try End & evaluate again.',
        ),
      );
      return null;
    } finally {
      _isEvaluating = false;
    }
  }

  void clearError() {
    if (state.errorMessage == null) return;
    final nextStatus = state.messages.isEmpty
        ? ConversationStatus.error
        : ConversationStatus.active;
    emit(state.copyWith(clearError: true, status: nextStatus));
  }

  /// True when every visible message has a confirmed persistence write.
  bool get hasConfirmedSavedProgress {
    if (state.messages.isEmpty) return false;
    if (state.persistenceWarning != null) return false;
    return state.messages.every((m) => _persistedMessageIds.contains(m.id));
  }

  /// True when at least one on-screen message has not been confirmed saved.
  bool get hasPendingMessagePersistence {
    if (state.messages.isEmpty) return false;
    return state.persistenceWarning != null ||
        state.messages.any((m) => !_persistedMessageIds.contains(m.id));
  }

  /// Retries persistence for any message not yet confirmed saved.
  Future<bool> flushPendingPersistence() async {
    if (state.messages.isEmpty) return true;
    for (final message in state.messages) {
      if (_persistedMessageIds.contains(message.id)) continue;
      await _persistMessage(message);
    }
    return hasConfirmedSavedProgress;
  }

  ConversationMessage _ensureAiMessage(ConversationMessage reply) {
    final withSender = reply.isAi
        ? reply
        : ConversationMessage(
            id: reply.id.startsWith('ai-')
                ? reply.id
                : 'ai-${DateTime.now().microsecondsSinceEpoch}',
            sender: MessageSender.ai,
            text: reply.text,
            createdAt: reply.createdAt,
            source: reply.source,
          );
    if (withSender.source != null) return withSender;
    return withSender.copyWith(source: _defaultAiSource());
  }

  String _defaultAiSource() {
    final service = aiService;
    if (service is QuotaFallbackConversationAiService) {
      return service.isUsingFallback
          ? PractiseMessageSource.mock
          : PractiseMessageSource.gemini;
    }
    if (service is GeminiConversationAiService) {
      return PractiseMessageSource.gemini;
    }
    return PractiseMessageSource.mock;
  }

  Future<void> _persistMessage(ConversationMessage message) async {
    if (_persistedMessageIds.contains(message.id)) return;
    try {
      await practiseSessionService.saveMessage(
        sessionId: state.sessionId,
        message: message,
      );
      _persistedMessageIds.add(message.id);
      if (state.persistenceWarning != null && !isClosed) {
        emit(state.copyWith(clearPersistenceWarning: true));
      }
    } catch (error) {
      if (isClosed) return;
      emit(
        state.copyWith(
          persistenceWarning: _persistenceErrorMessage(error),
        ),
      );
    }
  }

  Future<void> _syncFallbackFlag() async {
    final service = aiService;
    if (service is! QuotaFallbackConversationAiService) return;
    try {
      await practiseSessionService.touchSession(
        sessionId: state.sessionId,
        usingMockFallback: service.isUsingFallback,
      );
    } catch (_) {
      // Non-fatal metadata sync.
    }
  }

  Object _wrapMessageLoadError(Object error) {
    if (error is FirestoreServiceException) return error;
    return const FirestoreServiceException(
      'Could not load conversation messages. Please try again.',
      code: 'unavailable',
    );
  }

  String _restoreErrorMessage(Object error) {
    if (error is FirestoreServiceException) return error.message;
    if (error is StateError) return error.message;
    if (error is ConversationAiException) return error.userMessage;
    return 'Could not restore this conversation. Please try again.';
  }

  String _persistenceErrorMessage(Object error) {
    if (error is FirestoreServiceException) return error.message;
    return 'Could not confirm saving this message. It may sync when you are back online.';
  }

  String _userFacingError(Object error, {required String fallback}) {
    if (error is ConversationAiException) return error.userMessage;
    return fallback;
  }

  void _endAiSession() {
    final service = aiService;
    if (service is QuotaFallbackConversationAiService) {
      service.endSession();
    } else if (service is GeminiConversationAiService) {
      service.endConversation();
    }
  }

  @override
  Future<void> close() {
    _endAiSession();
    return super.close();
  }
}
