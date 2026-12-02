import 'package:ai_lingo_user_app/features/scenarios/services/gemini_conversation_ai_service.dart';
import 'package:firebase_ai/firebase_ai.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('QuotaExceeded with quota wording maps to quota_exceeded', () {
    final mapped = GeminiConversationAiService.mapGeminiError(
      QuotaExceeded(
        'You exceeded your current quota, please check your plan and billing details.',
      ),
    );
    expect(mapped.code, 'quota_exceeded');
    expect(mapped.userMessage.toLowerCase(), contains('usage limit'));
    expect(mapped.diagnosticSummary, contains('QuotaExceeded'));
  });

  test('RESOURCE_EXHAUSTED without quota maps to rate_limit', () {
    final mapped = GeminiConversationAiService.mapGeminiError(
      ServerException('RESOURCE_EXHAUSTED: too many requests'),
    );
    expect(mapped.code, 'rate_limit');
    expect(mapped.userMessage.toLowerCase(), contains('too many requests'));
  });

  test('HTTP 429 maps to rate_limit not quota', () {
    final mapped = GeminiConversationAiService.mapGeminiError(
      ServerException('HTTP 429: rate limit exceeded'),
    );
    expect(mapped.code, 'rate_limit');
  });

  test('permission errors stay permission_denied', () {
    final mapped = GeminiConversationAiService.mapGeminiError(
      ServerException('403 PERMISSION_DENIED: App Check required'),
    );
    expect(mapped.code, 'permission_denied');
  });

  test('model unavailable uses specific wording only', () {
    final mapped = GeminiConversationAiService.mapGeminiError(
      ServerException('models/gemini-2.5-flash is no longer available to new users'),
    );
    expect(mapped.code, 'model_unavailable');
  });

  test('generic server errors are not labeled as quota', () {
    final mapped = GeminiConversationAiService.mapGeminiError(
      ServerException('internal error while generating content'),
    );
    expect(mapped.code, 'server');
    expect(mapped.userMessage.toLowerCase(), isNot(contains('usage limit')));
  });
}
