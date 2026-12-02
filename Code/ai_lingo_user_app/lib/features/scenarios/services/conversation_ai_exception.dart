/// User-facing failure from the conversation AI partner (Gemini / Firebase AI).
///
/// [userMessage] is safe to show in the UI.
/// [code] and [diagnosticSummary] are for logging / classification only.
class ConversationAiException implements Exception {
  const ConversationAiException({
    required this.userMessage,
    this.code = 'unknown',
    this.cause,
    this.diagnosticSummary,
  });

  final String userMessage;
  final String code;
  final Object? cause;

  /// Sanitized original error details (type / status / message snippet).
  /// Never include API keys, tokens, or personal data.
  final String? diagnosticSummary;

  @override
  String toString() {
    final diag = diagnosticSummary;
    if (diag == null || diag.isEmpty) {
      return 'ConversationAiException($code): $userMessage';
    }
    return 'ConversationAiException($code): $userMessage | $diag';
  }
}
