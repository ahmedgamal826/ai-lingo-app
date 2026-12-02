/// Shared text matching helpers for scenario-aware local mock partners.
class SmartMockTextNormalizer {
  SmartMockTextNormalizer._();

  static String normalize(String raw) {
    var text = raw.trim().toLowerCase();
    text = text.replaceAll(RegExp(r'[^\w\s:/\-]'), ' ');
    return text.replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  static bool isLowSignal(String raw) {
    final text = normalize(raw);
    return text.isEmpty || !RegExp(r'[a-z0-9]').hasMatch(text);
  }

  static bool containsAny(String normalized, Iterable<String> cues) {
    for (final cue in cues) {
      final value = cue.trim().toLowerCase();
      if (value.isEmpty) continue;
      if (value.contains(' ')) {
        if (normalized.contains(value)) return true;
      } else if (RegExp('\\b${RegExp.escape(value)}\\b').hasMatch(normalized)) {
        return true;
      }
    }
    return false;
  }
}
