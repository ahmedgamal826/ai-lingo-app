import 'package:ai_lingo_user_app/core/constants/app_assets.dart';
import 'package:ai_lingo_user_app/core/constants/app_strings.dart';
import 'package:ai_lingo_user_app/features/scenarios/models/conversation_models.dart';
import 'package:ai_lingo_user_app/features/scenarios/models/scenario_models.dart';
import 'package:ai_lingo_user_app/features/scenarios/services/conversation_ai_service.dart';
import 'package:ai_lingo_user_app/features/scenarios/services/mock_conversation_evaluation_service.dart';
import 'package:ai_lingo_user_app/features/scenarios/services/practise_session_service.dart';
import 'package:ai_lingo_user_app/features/scenarios/viewmodels/conversation_cubit.dart';
import 'package:ai_lingo_user_app/features/scenarios/widgets/leave_conversation_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _AiService implements ConversationAiService {
  @override
  PartnerAvailability get availability => PartnerAvailability.online;

  @override
  Future<ConversationMessage> createOpeningMessage({
    required ScenarioItem scenario,
    required ScenarioConversationProfile profile,
    String? levelLabel,
  }) async {
    return ConversationMessage(
      id: 'ai-open',
      sender: MessageSender.ai,
      text: profile.openingMessage,
      createdAt: DateTime.now(),
      source: 'mock',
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
    return ConversationMessage(
      id: 'ai-reply',
      sender: MessageSender.ai,
      text: 'Got it',
      createdAt: DateTime.now(),
      source: 'mock',
    );
  }
}

void main() {
  const restaurant = ScenarioItem(
    title: 'Restaurant',
    description: 'Practice',
    meta: '8 min',
    iconAsset: AppAssets.utensils,
  );

  testWidgets('Stay dismisses centered dialog without leaving', (tester) async {
    var left = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            return Scaffold(
              body: TextButton(
                onPressed: () async {
                  final result = await LeaveConversationDialog.show(
                    context,
                    progressSaved: true,
                  );
                  left = result == true;
                },
                child: const Text('open'),
              ),
            );
          },
        ),
      ),
    );

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.byType(Dialog), findsOneWidget);
    expect(find.byType(BottomSheet), findsNothing);
    expect(find.text(AppStrings.conversationLeaveTitle), findsOneWidget);
    expect(find.text(AppStrings.conversationLeaveProgressTitle), findsOneWidget);

    await tester.tap(find.text(AppStrings.quizStay));
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.conversationLeaveTitle), findsNothing);
    expect(left, isFalse);
  });

  testWidgets('Leave confirms centered dialog; no bottom sheet is used',
      (tester) async {
    bool? left;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            return Scaffold(
              body: TextButton(
                onPressed: () async {
                  left = await LeaveConversationDialog.show(
                    context,
                    progressSaved: false,
                  );
                },
                child: const Text('open'),
              ),
            );
          },
        ),
      ),
    );

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.byType(Dialog), findsOneWidget);
    expect(find.byType(BottomSheet), findsNothing);
    expect(
      find.text(AppStrings.conversationLeaveProgressWarningTitle),
      findsOneWidget,
    );

    await tester.tap(find.text(AppStrings.quizLeave));
    await tester.pumpAndSettle();
    expect(left, isTrue);
  });

  test('confirmed progress and flush keep the same sessionId', () async {
    final store = FakePractiseSessionService();
    final cubit = ConversationCubit(
      scenario: restaurant,
      resumeLatestInProgress: false,
      launchMode: PracticeLaunchMode.freshAttempt,
      aiService: _AiService(),
      evaluationService:
          MockConversationEvaluationService(latency: Duration.zero),
      practiseSessionService: store,
    );
    await cubit.stream.firstWhere(
      (s) => s.messages.isNotEmpty && !s.isAiTyping,
    );
    final sessionId = cubit.state.sessionId;
    expect(cubit.hasConfirmedSavedProgress, isTrue);
    expect(cubit.hasPendingMessagePersistence, isFalse);

    store.failNextWrite = true;
    await cubit.sendMessage('I would like a table for two please tonight');
    expect(cubit.hasPendingMessagePersistence, isTrue);
    expect(cubit.hasConfirmedSavedProgress, isFalse);

    final createBefore = store.createCalls;
    final flushed = await cubit.flushPendingPersistence();
    expect(flushed || cubit.state.persistenceWarning != null, isTrue);
    expect(cubit.state.sessionId, sessionId);
    expect(store.createCalls, createBefore);
    expect(store.sessions.containsKey(sessionId), isTrue);
    await cubit.close();
  });
}
