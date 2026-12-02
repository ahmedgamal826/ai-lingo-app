import 'package:ai_lingo_user_app/core/constants/app_assets.dart';
import 'package:ai_lingo_user_app/core/constants/app_strings.dart';
import 'package:ai_lingo_user_app/features/scenarios/models/conversation_models.dart';
import 'package:ai_lingo_user_app/features/scenarios/models/scenario_models.dart';
import 'package:ai_lingo_user_app/features/scenarios/services/restaurant_mock/restaurant_mock_conversation_ai_service.dart';
import 'package:ai_lingo_user_app/features/scenarios/viewmodels/conversation_cubit.dart';
import 'package:ai_lingo_user_app/features/scenarios/widgets/conversation_message_bubble.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const restaurant = ScenarioItem(
    title: 'Restaurant',
    description: 'Order with confidence',
    meta: '8 min · Everyday',
    iconAsset: AppAssets.utensils,
  );

  testWidgets('renders correct role labels for user and AI messages', (
    tester,
  ) async {
    final now = DateTime(2026, 1, 1);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListView(
            children: [
              ConversationMessageBubble(
                message: ConversationMessage(
                  id: 'u1',
                  sender: MessageSender.user,
                  text: 'I want to book a table.',
                  createdAt: now,
                ),
              ),
              ConversationMessageBubble(
                message: ConversationMessage(
                  id: 'a1',
                  sender: MessageSender.ai,
                  text: 'How many people should I note for the table?',
                  createdAt: now,
                ),
              ),
            ],
          ),
        ),
      ),
    );

    expect(find.text(AppStrings.conversationYouLabel), findsOneWidget);
    expect(find.text(AppStrings.conversationAiLabel), findsOneWidget);
    expect(
      find.text('I want to book a table.'),
      findsOneWidget,
    );
    expect(
      find.text('How many people should I note for the table?'),
      findsOneWidget,
    );
  });

  test('Cubit reservation flow keeps roles, order, and no duplicates', () async {
    final service = RestaurantMockConversationAiService(latency: Duration.zero);
    final cubit = ConversationCubit(
      scenario: restaurant,
      levelLabel: 'B1 Intermediate',
      aiService: service,
    );

    await cubit.stream.firstWhere(
      (s) => s.messages.isNotEmpty && !s.isAiTyping,
    );

    expect(cubit.state.messages.single.sender, MessageSender.ai);

    await cubit.sendMessage('I want to book a table.');
    expect(cubit.state.messages.length, 3);
    expect(cubit.state.messages[1].sender, MessageSender.user);
    expect(cubit.state.messages[1].text, 'I want to book a table.');
    expect(cubit.state.messages[2].sender, MessageSender.ai);
    expect(
      cubit.state.messages.where((m) => m.text == 'I want to book a table.').length,
      1,
    );

    await cubit.sendMessage('4 people');
    expect(cubit.state.messages.length, 5);
    expect(cubit.state.messages[3].sender, MessageSender.user);
    expect(cubit.state.messages[3].text, '4 people');
    expect(cubit.state.messages[4].sender, MessageSender.ai);
    expect(service.sessionContext.guestCount, 4);
    expect(cubit.state.isAiTyping, isFalse);

    await cubit.sendMessage('???');
    expect(cubit.state.messages.last.sender, MessageSender.ai);
    expect(cubit.state.messages.last.text.toLowerCase(), contains('sorry'));
    expect(
      cubit.state.messages.where((m) => m.sender == MessageSender.user).length,
      3,
    );

    await cubit.close();
  });
}
