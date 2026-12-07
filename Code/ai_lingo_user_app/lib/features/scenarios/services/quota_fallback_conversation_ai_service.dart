import 'dart:developer' as developer;

import 'package:flutter/foundation.dart';

import '../models/conversation_models.dart';
import '../models/scenario_models.dart';
import 'conversation_ai_exception.dart';
import 'conversation_ai_service.dart';
import 'gemini_conversation_ai_service.dart';
import 'smart_mock_shared/scenario_smart_mock_ai_service.dart';

/// Keeps [primary] (Gemini) as the default partner and switches to [fallback]
/// for the rest of the conversation session after an approved soft failure —
/// without retrying Gemini for that same turn.
///
/// Approved fallback codes: `quota_exceeded`, `rate_limit`, `timeout`,
/// `no_internet`, `unavailable`.
class QuotaFallbackConversationAiService implements ConversationAiService {
  QuotaFallbackConversationAiService({
    required this.primary,
    required this.fallback,
  });

  static const Set<String> fallbackErrorCodes = {
    'quota_exceeded',
    'rate_limit',
    'timeout',
    'no_internet',
    'unavailable',
  };

  final ConversationAiService primary;
  final ConversationAiService fallback;

  bool _fallbackActive = false;
  bool _fallbackHydrated = false;

  /// Whether this session is serving local mock replies after a soft failure.
  bool get isUsingFallback => _fallbackActive;

  @visibleForTesting
  static bool shouldFallback(ConversationAiException error) =>
      fallbackErrorCodes.contains(error.code);

  @override
  PartnerAvailability get availability =>
      _fallbackActive ? fallback.availability : primary.availability;

  @override
  Future<ConversationMessage> createOpeningMessage({
    required ScenarioItem scenario,
    required ScenarioConversationProfile profile,
    String? levelLabel,
  }) async {
    if (_fallbackActive) {
      return fallback.createOpeningMessage(
        scenario: scenario,
        profile: profile,
        levelLabel: levelLabel,
      );
    }
    try {
      return await primary.createOpeningMessage(
        scenario: scenario,
        profile: profile,
        levelLabel: levelLabel,
      );
    } on ConversationAiException catch (error) {
      if (!shouldFallback(error)) rethrow;
      _fallbackActive = true;
      _trace(
        'opening_fallback_activated code=${error.code} '
        'scenario=${profile.scenarioKey}',
      );
      return fallback.createOpeningMessage(
        scenario: scenario,
        profile: profile,
        levelLabel: levelLabel,
      );
    }
  }

  @override
  Future<ConversationMessage> generateReply({
    required ScenarioItem scenario,
    required ScenarioConversationProfile profile,
    required List<ConversationMessage> history,
    required String userMessage,
    String? levelLabel,
  }) async {
    if (_fallbackActive) {
      return _fallbackReply(
        scenario: scenario,
        profile: profile,
        history: history,
        userMessage: userMessage,
        levelLabel: levelLabel,
      );
    }

    try {
      return await primary.generateReply(
        scenario: scenario,
        profile: profile,
        history: history,
        userMessage: userMessage,
        levelLabel: levelLabel,
      );
    } on ConversationAiException catch (error) {
      if (!shouldFallback(error)) {
        rethrow;
      }
      _fallbackActive = true;
      _trace(
        'fallback_activated code=${error.code} '
        'scenario=${profile.scenarioKey}',
      );
      // Do not call Gemini again for this user message.
      return _fallbackReply(
        scenario: scenario,
        profile: profile,
        history: history,
        userMessage: userMessage,
        levelLabel: levelLabel,
      );
    }
  }

  Future<ConversationMessage> _fallbackReply({
    required ScenarioItem scenario,
    required ScenarioConversationProfile profile,
    required List<ConversationMessage> history,
    required String userMessage,
    String? levelLabel,
  }) async {
    _trace(
      'fallback_reply_started scenario=${profile.scenarioKey} '
      'chars=${userMessage.trim().length}',
    );
    _ensureFallbackHydrated(history, userMessage);

    final reply = await fallback.generateReply(
      scenario: scenario,
      profile: profile,
      history: history,
      userMessage: userMessage,
      levelLabel: levelLabel,
    );
    _trace(
      'fallback_reply_completed scenario=${profile.scenarioKey} '
      'replyChars=${reply.text.trim().length}',
    );
    // Internal marker that this turn came from local fallback, not Gemini.
    // Force AI sender so fallback replies never render as YOU.
    return ConversationMessage(
      id: 'ai-fallback-${DateTime.now().microsecondsSinceEpoch}',
      sender: MessageSender.ai,
      text: reply.text,
      createdAt: reply.createdAt,
      source: 'mock',
    );
  }

  /// Rebuilds Smart Mock context from prior turns once when fallback starts.
  void _ensureFallbackHydrated(
    List<ConversationMessage> history,
    String userMessage,
  ) {
    if (_fallbackHydrated) return;
    final mock = fallback;
    if (mock is! ScenarioSmartMockAiService) {
      _fallbackHydrated = true;
      return;
    }

    // History from Cubit includes the current user turn — exclude it so
    // generateReply can apply that turn exactly once.
    var prior = history;
    if (prior.isNotEmpty &&
        prior.last.isUser &&
        prior.last.text.trim() == userMessage.trim()) {
      prior = prior.sublist(0, prior.length - 1);
    }
    mock.hydrateFromHistory(prior);
    _fallbackHydrated = true;
  }

  /// Restores a prior soft-fallback decision when resuming a saved session.
  ///
  /// Call [markFallbackHydrated] after Cubit hydrates the mock from Firestore.
  void restoreFallbackActive(bool active) {
    _fallbackActive = active;
    if (!active) {
      _fallbackHydrated = false;
    }
  }

  /// Marks Smart Mock context as already rebuilt (e.g. after session restore).
  void markFallbackHydrated([bool hydrated = true]) {
    _fallbackHydrated = hydrated;
  }

  /// Releases wrapped Gemini session state when the Cubit closes or retries.
  void endSession() {
    final service = primary;
    if (service is GeminiConversationAiService) {
      service.endConversation();
    }
  }

  void _trace(String message) {
    if (kDebugMode) {
      developer.log(message, name: 'QuotaFallbackConversationAiService');
    }
  }
}
