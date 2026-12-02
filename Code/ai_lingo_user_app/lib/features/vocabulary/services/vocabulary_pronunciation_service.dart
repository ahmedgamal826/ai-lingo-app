import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';

/// Shared English word pronunciation via the existing `flutter_tts` package.
///
/// Pronounces the word itself (not its meaning). Prevents overlapping playback.
class VocabularyPronunciationService {
  VocabularyPronunciationService._();

  static final VocabularyPronunciationService instance =
      VocabularyPronunciationService._();

  final FlutterTts _tts = FlutterTts();
  bool _configured = false;
  bool _isSpeaking = false;
  String? _activeWord;

  bool get isSpeaking => _isSpeaking;
  String? get activeWord => _activeWord;

  Future<void> ensureConfigured() async {
    if (_configured) return;
    await _tts.setLanguage('en-US');
    await _tts.setSpeechRate(0.45);
    await _tts.setPitch(1.0);
    _tts.setCompletionHandler(() {
      _isSpeaking = false;
      _activeWord = null;
    });
    _tts.setCancelHandler(() {
      _isSpeaking = false;
      _activeWord = null;
    });
    _tts.setErrorHandler((message) {
      debugPrint('Vocabulary TTS error: $message');
      _isSpeaking = false;
      _activeWord = null;
    });
    _configured = true;
  }

  /// Speaks [word]. Stops any in-flight utterance first.
  Future<void> speakWord(String word) async {
    final trimmed = word.trim();
    if (trimmed.isEmpty) {
      throw StateError('Cannot pronounce an empty word.');
    }
    await ensureConfigured();
    await _tts.stop();
    _isSpeaking = true;
    _activeWord = trimmed;
    final result = await _tts.speak(trimmed);
    // Some platforms return 0/1; treat explicit failure as an error.
    if (result is int && result != 1 && result != 0) {
      _isSpeaking = false;
      _activeWord = null;
      throw StateError('Pronunciation engine rejected "$trimmed".');
    }
  }

  Future<void> stop() async {
    await _tts.stop();
    _isSpeaking = false;
    _activeWord = null;
  }
}
