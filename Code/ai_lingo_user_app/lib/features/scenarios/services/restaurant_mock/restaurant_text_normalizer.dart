/// Normalizes learner text for local matching while callers keep the original.
class RestaurantTextNormalizer {
  RestaurantTextNormalizer._();

  static String normalize(String raw) {
    var text = raw.trim().toLowerCase();
    text = text.replaceAll(RegExp(r'[^\w\s:/\-]'), ' ');
    text = text.replaceAll(RegExp(r'\s+'), ' ').trim();
    return text;
  }

  /// True when input has no useful words (empty / punctuation-only after normalize).
  static bool isLowSignal(String raw) {
    final normalized = normalize(raw);
    if (normalized.isEmpty) return true;
    return !RegExp(r'[a-z0-9]').hasMatch(normalized);
  }

  static bool containsAny(String normalized, Iterable<String> cues) {
    for (final cue in cues) {
      final trimmed = cue.trim().toLowerCase();
      if (trimmed.isEmpty) continue;
      // Multi-word phrases keep substring matching ("book a table").
      if (trimmed.contains(' ')) {
        if (normalized.contains(trimmed)) return true;
        continue;
      }
      // Single tokens need word boundaries so "hi" ≠ "chicken".
      if (RegExp('\\b${RegExp.escape(trimmed)}\\b').hasMatch(normalized)) {
        return true;
      }
    }
    return false;
  }
}
