import 'dart:async';
import 'dart:developer' as developer;

import 'package:firebase_ai/firebase_ai.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../data/scenario_system_instructions.dart';
import '../models/conversation_models.dart';
import '../models/scenario_models.dart';
import 'conversation_ai_exception.dart';
import 'conversation_ai_service.dart';

/// Live AI Partner powered by Firebase AI Logic (Gemini Developer API).
///
/// Conversation continuity uses [ChatSession] — do not treat each reply as a
/// brand-new model call without history.
///
/// Opening uses the scenario profile greeting locally (no Gemini billable call)
/// and seeds the [ChatSession] so the first user message continues context.
/// Each user reply issues exactly one `sendMessage` / generateContent request.
class GeminiConversationAiService implements ConversationAiService {
  GeminiConversationAiService({
    this.modelName = defaultModelName,
    this.requestTimeout = defaultRequestTimeout,
    FirebaseAI? firebaseAI,
  }) : _firebaseAI = firebaseAI;

  /// Current flash model for chat practice (Gemini Developer API via Firebase).
  ///
  /// Gemini 3.x ignores sampling knobs like temperature/topK/topP; do not set
  /// frequencyPenalty, presencePenalty, or candidateCount (they return 400).
  /// Always-on thinking defaults to MEDIUM — use [ThinkingLevel.low] for chat.
  static const String defaultModelName = 'gemini-3.8-flash';

  /// Single source of truth for Gemini request timeouts in this service.
  static const Duration defaultRequestTimeout = Duration(seconds: 60);

  final String modelName;
  final Duration requestTimeout;
  final FirebaseAI? _firebaseAI;

  ChatSession? _chat;
  String? _activeScenarioKey;
  Future<String>? _inFlightSend;
  Future<ConversationMessage>? _inFlightOpening;
  bool _openingReady = false;
  int _apiRequestSeq = 0;

  /// Billable Gemini generateContent calls in this service instance (debug).
  @visibleForTesting
  int get debugApiRequestCount => _apiRequestSeq;

  @override
  PartnerAvailability get availability => PartnerAvailability.online;

  FirebaseAI get _ai => _firebaseAI ?? FirebaseAI.googleAI();

  @override
  Future<ConversationMessage> createOpeningMessage({
    required ScenarioItem scenario,
    required ScenarioConversationProfile profile,
    String? levelLabel,
  }) {
    final existing = _inFlightOpening;
    if (existing != null) {
      _trace('opening_deduped_in_flight scenario=${profile.scenarioKey}');
      return existing;
    }

    if (_openingReady &&
        _chat != null &&
        _activeScenarioKey == profile.scenarioKey) {
      _trace('opening_already_ready scenario=${profile.scenarioKey}');
      return Future.value(
        ConversationMessage(
          id: 'ai-open-cached-${DateTime.now().microsecondsSinceEpoch}',
          sender: MessageSender.ai,
          text: profile.openingMessage,
          createdAt: DateTime.now(),
        ),
      );
    }

    final future = _createOpeningMessage(
      scenario: scenario,
      profile: profile,
      levelLabel: levelLabel ?? profile.levelLabel,
    );
    _inFlightOpening = future;
    return future.whenComplete(() {
      if (identical(_inFlightOpening, future)) {
        _inFlightOpening = null;
      }
    });
  }

  Future<ConversationMessage> _createOpeningMessage({
    required ScenarioItem scenario,
    required ScenarioConversationProfile profile,
    required String levelLabel,
  }) async {
    _trace(
      'opening_started scenario=${profile.scenarioKey} '
      'apiCallsBefore=$_apiRequestSeq',
    );

    // Local greeting — avoids a billable Gemini call (and quota burn) on open.
    // ChatSession is seeded with this model turn so context continues.
    await _ensureChatSession(
      scenario: scenario,
      profile: profile,
      levelLabel: levelLabel,
      reuseExisting: false,
      seedModelOpening: profile.openingMessage,
    );

    _openingReady = true;
    _trace(
      'opening_ready_local scenario=${profile.scenarioKey} '
      'apiCallsAfter=$_apiRequestSeq (expected unchanged)',
    );

    return ConversationMessage(
      id: 'ai-open-${DateTime.now().microsecondsSinceEpoch}',
      sender: MessageSender.ai,
      text: profile.openingMessage,
      createdAt: DateTime.now(),
      source: 'gemini',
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
    final text = userMessage.trim();
    if (text.isEmpty) {
      throw const ConversationAiException(
        code: 'empty_message',
        userMessage: 'Please type a message before sending.',
      );
    }

    await _ensureChatSession(
      scenario: scenario,
      profile: profile,
      levelLabel: levelLabel ?? profile.levelLabel,
      reuseExisting: true,
      seedModelOpening: null,
      priorMessages: history,
      currentUserMessage: text,
    );

    final reply = await _send(text, phase: 'reply');

    return ConversationMessage(
      id: 'ai-${DateTime.now().microsecondsSinceEpoch}',
      sender: MessageSender.ai,
      text: reply,
      createdAt: DateTime.now(),
      source: 'gemini',
    );
  }

  /// Ends the active chat session and frees local session state.
  void endConversation() {
    _chat = null;
    _activeScenarioKey = null;
    _inFlightSend = null;
    _inFlightOpening = null;
    _openingReady = false;
    _trace('session_ended apiCallsTotal=$_apiRequestSeq');
  }

  Future<void> _ensureChatSession({
    required ScenarioItem scenario,
    required ScenarioConversationProfile profile,
    required String levelLabel,
    required bool reuseExisting,
    required String? seedModelOpening,
    List<ConversationMessage>? priorMessages,
    String? currentUserMessage,
  }) async {
    _assertFirebaseReady();

    if (reuseExisting &&
        _chat != null &&
        _activeScenarioKey == profile.scenarioKey) {
      _trace('chat_session_reused scenario=${profile.scenarioKey}');
      return;
    }

    _chat = null;
    _activeScenarioKey = null;
    _openingReady = false;

    final systemText = ScenarioSystemInstructions.forScenario(
      scenario: scenario,
      profile: profile,
      levelLabel: levelLabel,
    );

    try {
      _trace(
        'model_init_started model=$modelName '
        'systemChars=${systemText.length}',
      );
      final model = _ai.generativeModel(
        model: modelName,
        systemInstruction: Content.system(systemText),
        generationConfig: GenerationConfig(
          maxOutputTokens: 256,
          thinkingConfig: ThinkingConfig.withThinkingLevel(
            ThinkingLevel.low,
            includeThoughts: false,
          ),
        ),
      );
      _trace('model_initialized model=$modelName');

      final history = <Content>[];
      final restored = _contentsFromPriorMessages(
        priorMessages,
        currentUserMessage: currentUserMessage,
      );
      if (restored.isNotEmpty) {
        history.addAll(restored);
      } else {
        final seed = seedModelOpening?.trim();
        if (seed != null && seed.isNotEmpty) {
          history.add(Content.model([TextPart(seed)]));
        }
      }

      _chat = model.startChat(history: history);
      _activeScenarioKey = profile.scenarioKey;
      _trace(
        'chat_session_created scenario=${profile.scenarioKey} '
        'seededHistory=${history.length}',
      );
    } catch (error, stack) {
      _logFailure('model_or_session_failed', error, stack);
      throw mapGeminiError(error);
    }
  }

  /// Builds Gemini chat history from saved turns, excluding the current send.
  @visibleForTesting
  static List<Content> contentsFromPriorMessages(
    List<ConversationMessage>? messages, {
    String? currentUserMessage,
  }) =>
      _contentsFromPriorMessages(
        messages,
        currentUserMessage: currentUserMessage,
      );

  static List<Content> _contentsFromPriorMessages(
    List<ConversationMessage>? messages, {
    String? currentUserMessage,
  }) {
    if (messages == null || messages.isEmpty) return const [];

    var turns = messages;
    final current = currentUserMessage?.trim();
    if (current != null &&
        current.isNotEmpty &&
        turns.isNotEmpty &&
        turns.last.isUser &&
        turns.last.text.trim() == current) {
      turns = turns.sublist(0, turns.length - 1);
    }

    final contents = <Content>[];
    for (final message in turns) {
      final text = message.text.trim();
      if (text.isEmpty) continue;
      if (message.isUser) {
        contents.add(Content('user', [TextPart(text)]));
      } else if (message.isAi) {
        contents.add(Content.model([TextPart(text)]));
      }
    }
    return contents;
  }

  Future<String> _send(String text, {required String phase}) async {
    final chat = _chat;
    if (chat == null) {
      throw const ConversationAiException(
        code: 'session_missing',
        userMessage: 'The conversation session is not ready. Please try again.',
      );
    }

    if (_inFlightSend != null) {
      throw const ConversationAiException(
        code: 'request_in_flight',
        userMessage:
            'The AI partner is still answering. Please wait for the current reply.',
      );
    }

    final requestId = ++_apiRequestSeq;
    final stopwatch = Stopwatch()..start();
    _trace(
      'request_sent phase=$phase id=$requestId chars=${text.length} '
      'timeoutMs=${requestTimeout.inMilliseconds}',
    );

    final future = () async {
      try {
        _trace('request_awaiting_send phase=$phase id=$requestId');
        final response = await chat
            .sendMessage(Content.text(text))
            .timeout(requestTimeout);
        final reply = response.text?.trim() ?? '';
        stopwatch.stop();
        _trace(
          'response_received phase=$phase id=$requestId '
          'durationMs=${stopwatch.elapsedMilliseconds} '
          'replyChars=${reply.length}',
        );
        if (reply.isEmpty) {
          throw const ConversationAiException(
            code: 'empty_response',
            userMessage:
                'The AI partner returned an empty reply. Please try again.',
          );
        }
        return reply;
      } on TimeoutException catch (error, stack) {
        stopwatch.stop();
        _logFailure(
          'request_timeout phase=$phase id=$requestId '
          'durationMs=${stopwatch.elapsedMilliseconds}',
          error,
          stack,
        );
        throw ConversationAiException(
          code: 'timeout',
          userMessage:
              'The AI partner took too long to reply. Check your connection and try again.',
          cause: error,
          diagnosticSummary: 'TimeoutException after ${requestTimeout.inSeconds}s',
        );
      } catch (error, stack) {
        stopwatch.stop();
        if (error is ConversationAiException) {
          _logFailure(
            'request_failed phase=$phase id=$requestId code=${error.code} '
            'durationMs=${stopwatch.elapsedMilliseconds} '
            'diag=${error.diagnosticSummary ?? ''}',
            error.cause ?? error,
            stack,
          );
          rethrow;
        }
        final mapped = mapGeminiError(error);
        _logFailure(
          'request_failed phase=$phase id=$requestId code=${mapped.code} '
          'durationMs=${stopwatch.elapsedMilliseconds} '
          'diag=${mapped.diagnosticSummary ?? error.runtimeType}',
          error,
          stack,
        );
        throw mapped;
      }
    }();

    _inFlightSend = future;
    try {
      return await future;
    } finally {
      if (identical(_inFlightSend, future)) {
        _inFlightSend = null;
      }
    }
  }

  void _assertFirebaseReady() {
    if (Firebase.apps.isEmpty) {
      throw const ConversationAiException(
        code: 'firebase_not_initialized',
        userMessage:
            'Firebase is not initialized. Restart the app and try again.',
      );
    }
  }

  /// Maps Firebase / Gemini exceptions to typed [ConversationAiException]s.
  @visibleForTesting
  static ConversationAiException mapGeminiError(Object error) {
    if (error is ConversationAiException) return error;

    final diagnostic = _diagnosticSummary(error);

    if (error is TimeoutException) {
      return ConversationAiException(
        code: 'timeout',
        userMessage:
            'The AI partner took too long to reply. Check your connection and try again.',
        cause: error,
        diagnosticSummary: diagnostic,
      );
    }

    if (error is FirebaseException) {
      final code = error.code.toLowerCase();
      final message = (error.message ?? '').toLowerCase();
      if (code.contains('app-check') ||
          message.contains('app check') ||
          message.contains('appcheck')) {
        return ConversationAiException(
          code: 'app_check',
          userMessage:
              'App Check verification failed. Register a debug token in Firebase Console (App Check → Apps → Manage debug tokens), then try again.',
          cause: error,
          diagnosticSummary: diagnostic,
        );
      }
      if (code == 'resource-exhausted' ||
          code.contains('resource_exhausted') ||
          message.contains('resource_exhausted')) {
        return ConversationAiException(
          code: 'rate_limit',
          userMessage:
              'Too many requests to the AI partner right now. Wait a moment, then try again.',
          cause: error,
          diagnosticSummary: diagnostic,
        );
      }
      if (code == 'permission-denied' ||
          (message.contains('permission') && !message.contains('app check'))) {
        return ConversationAiException(
          code: 'permission_denied',
          userMessage:
              'Access to the AI partner was denied. Confirm Firebase AI Logic and App Check are enabled for this project.',
          cause: error,
          diagnosticSummary: diagnostic,
        );
      }
      if (code.contains('unavailable') || message.contains('unavailable')) {
        return ConversationAiException(
          code: 'unavailable',
          userMessage:
              'The AI partner is temporarily unavailable. Please try again shortly.',
          cause: error,
          diagnosticSummary: diagnostic,
        );
      }
    }

    if (error is ServiceApiNotEnabled) {
      return ConversationAiException(
        code: 'api_not_enabled',
        userMessage:
            'Firebase AI Logic is not enabled for this project. Enable it in the Firebase Console, then try again.',
        cause: error,
        diagnosticSummary: diagnostic,
      );
    }

    if (error is QuotaExceeded) {
      final message = error.message.toLowerCase();
      // SDK marks any message containing "quota" as QuotaExceeded; refine.
      final looksLikeRateLimit = message.contains('resource_exhausted') ||
          message.contains('rate limit') ||
          message.contains('rate-limit') ||
          RegExp(r'\b429\b').hasMatch(message);
      final looksLikeQuota = message.contains('quota') ||
          message.contains('billing') ||
          message.contains('plan');
      if (looksLikeRateLimit && !looksLikeQuota) {
        return ConversationAiException(
          code: 'rate_limit',
          userMessage:
              'Too many requests to the AI partner right now. Wait a moment, then try again.',
          cause: error,
          diagnosticSummary: diagnostic,
        );
      }
      return ConversationAiException(
        code: 'quota_exceeded',
        userMessage:
            'The AI usage limit was reached for this Firebase project. Wait for the quota to reset, or check Gemini / Firebase AI Logic quotas in the Console.',
        cause: error,
        diagnosticSummary: diagnostic,
      );
    }

    if (error is UnsupportedUserLocation) {
      return ConversationAiException(
        code: 'unsupported_location',
        userMessage:
            'Gemini is not available in your current location for this project.',
        cause: error,
        diagnosticSummary: diagnostic,
      );
    }

    if (error is InvalidApiKey) {
      return ConversationAiException(
        code: 'invalid_api_key',
        userMessage:
            'Firebase AI configuration looks invalid. Check the app Firebase setup.',
        cause: error,
        diagnosticSummary: diagnostic,
      );
    }

    if (error is ServerException) {
      final message = error.message.toLowerCase();
      if (message.contains('resource_exhausted') ||
          message.contains('rate limit') ||
          message.contains('rate-limit') ||
          message.contains('too many requests') ||
          RegExp(r'\b429\b').hasMatch(message)) {
        return ConversationAiException(
          code: 'rate_limit',
          userMessage:
              'Too many requests to the AI partner right now. Wait a moment, then try again.',
          cause: error,
          diagnosticSummary: diagnostic,
        );
      }
      if (message.contains('quota') ||
          message.contains('billing') ||
          message.contains('plan and billing')) {
        return ConversationAiException(
          code: 'quota_exceeded',
          userMessage:
              'The AI usage limit was reached for this Firebase project. Wait for the quota to reset, or check Gemini / Firebase AI Logic quotas in the Console.',
          cause: error,
          diagnosticSummary: diagnostic,
        );
      }
      if (message.contains('not found') ||
          message.contains('is not available') ||
          message.contains('no longer available') ||
          (message.contains('model') && message.contains('404'))) {
        return ConversationAiException(
          code: 'model_unavailable',
          userMessage:
              'The selected Gemini model is not available for this project. Enable a supported model in Firebase AI Logic.',
          cause: error,
          diagnosticSummary: diagnostic,
        );
      }
      if (message.contains('permission_denied') ||
          message.contains('permission denied') ||
          RegExp(r'\b403\b').hasMatch(message)) {
        return ConversationAiException(
          code: 'permission_denied',
          userMessage:
              'Access to Gemini was denied. Enable Firebase AI Logic / Gemini API and enforce App Check if required.',
          cause: error,
          diagnosticSummary: diagnostic,
        );
      }
      return ConversationAiException(
        code: 'server',
        userMessage:
            'The AI partner could not respond right now. Please try again.',
        cause: error,
        diagnosticSummary: diagnostic,
      );
    }

    if (error is FirebaseAIException) {
      final message = error.message.toLowerCase();
      if (message.contains('app check')) {
        return ConversationAiException(
          code: 'app_check',
          userMessage:
              'App Check verification failed. Register your debug token in Firebase Console, then retry.',
          cause: error,
          diagnosticSummary: diagnostic,
        );
      }
      if (message.contains('resource_exhausted') ||
          RegExp(r'\b429\b').hasMatch(message)) {
        return ConversationAiException(
          code: 'rate_limit',
          userMessage:
              'Too many requests to the AI partner right now. Wait a moment, then try again.',
          cause: error,
          diagnosticSummary: diagnostic,
        );
      }
      if (message.contains('quota')) {
        return ConversationAiException(
          code: 'quota_exceeded',
          userMessage:
              'The AI usage limit was reached for this Firebase project. Wait for the quota to reset, or check Gemini / Firebase AI Logic quotas in the Console.',
          cause: error,
          diagnosticSummary: diagnostic,
        );
      }
      return ConversationAiException(
        code: 'firebase_ai',
        userMessage:
            'The AI partner could not respond right now. Please try again.',
        cause: error,
        diagnosticSummary: diagnostic,
      );
    }

    final raw = error.toString().toLowerCase();
    if (raw.contains('socket') ||
        raw.contains('network') ||
        raw.contains('failed host lookup') ||
        raw.contains('connection refused') ||
        raw.contains('connection reset')) {
      return ConversationAiException(
        code: 'no_internet',
        userMessage:
            'No internet connection. Connect to the network and try again.',
        cause: error,
        diagnosticSummary: diagnostic,
      );
    }

    return ConversationAiException(
      code: 'unexpected',
      userMessage:
          'Something went wrong while talking to the AI partner. Please try again.',
      cause: error,
      diagnosticSummary: diagnostic,
    );
  }

  static String _diagnosticSummary(Object error) {
    if (error is FirebaseException) {
      final msg = _sanitize(error.message ?? '');
      return 'FirebaseException(code=${error.code}, message=$msg)';
    }
    if (error is FirebaseAIException) {
      return '${error.runtimeType}(message=${_sanitize(error.message)})';
    }
    return '${error.runtimeType}(${_sanitize(error.toString())})';
  }

  static String _sanitize(String raw) {
    var text = raw;
    text = text.replaceAll(
      RegExp(r'AIza[0-9A-Za-z\-_]{20,}'),
      '[redacted-key]',
    );
    text = text.replaceAll(
      RegExp(
        r'[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}',
      ),
      '[redacted-token]',
    );
    if (text.length > 280) {
      text = '${text.substring(0, 280)}…';
    }
    return text;
  }

  void _trace(String message) {
    if (kDebugMode) {
      developer.log(message, name: 'GeminiConversationAiService');
    }
  }

  void _logFailure(String message, Object error, StackTrace stack) {
    if (kDebugMode) {
      developer.log(
        message,
        name: 'GeminiConversationAiService',
        error: error,
        stackTrace: stack,
      );
    }
  }
}
