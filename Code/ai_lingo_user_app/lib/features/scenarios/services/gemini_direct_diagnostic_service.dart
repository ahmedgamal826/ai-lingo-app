import 'dart:async';
import 'dart:developer' as developer;

import 'package:firebase_ai/firebase_ai.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

/// One-shot direct Firebase AI Logic probe for isolating Gemini connectivity.
///
/// This bypasses the chat session flow and Smart Mock entirely.
class GeminiDirectDiagnosticService {
  GeminiDirectDiagnosticService({
    this.modelName = defaultModelName,
    this.timeout = defaultTimeout,
    FirebaseAI? firebaseAI,
  }) : _firebaseAI = firebaseAI;

  static const String defaultModelName = 'gemini-3.8-flash';
  static const Duration defaultTimeout = Duration(seconds: 20);

  final String modelName;
  final Duration timeout;
  final FirebaseAI? _firebaseAI;

  FirebaseAI get _ai => _firebaseAI ?? FirebaseAI.googleAI();

  Future<void> run() async {
    final projectId = Firebase.app().options.projectId;
    final startedAt = DateTime.now();
    final stopwatch = Stopwatch()..start();

    _log('projectId=$projectId');
    _log('model=$modelName');
    _log('startedAt=${startedAt.toIso8601String()}');

    try {
      final model = _ai.generativeModel(model: modelName);
      final response = await model
          .generateContent([
            Content.text('Reply with exactly: AI CONNECTION OK'),
          ])
          .timeout(timeout);

      stopwatch.stop();
      final text = response.text?.trim() ?? '';
      _log('success text="$text"');
      _log('elapsedMs=${stopwatch.elapsedMilliseconds}');
    } catch (error, stack) {
      stopwatch.stop();
      _log('failure error=$error');
      _log('elapsedMs=${stopwatch.elapsedMilliseconds}');
      if (kDebugMode) {
        developer.log(
          'direct_generate_content_failed',
          name: 'GeminiDirectDiagnosticService',
          error: error,
          stackTrace: stack,
        );
      }
    }
  }

  void _log(String message) {
    if (kDebugMode) {
      developer.log(message, name: 'GeminiDirectDiagnosticService');
    }
  }
}
