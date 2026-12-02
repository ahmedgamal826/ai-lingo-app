import 'package:ai_lingo_user_app/core/constants/app_assets.dart';
import 'package:ai_lingo_user_app/features/scenarios/data/scenario_conversation_profiles.dart';
import 'package:ai_lingo_user_app/features/scenarios/data/scenario_system_instructions.dart';
import 'package:ai_lingo_user_app/features/scenarios/models/scenario_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const restaurant = ScenarioItem(
    title: 'Restaurant',
    description: 'Order with confidence',
    meta: '8 min · Everyday',
    iconAsset: AppAssets.utensils,
  );

  test('restaurant instructions include role, level, and scenario metadata', () {
    final profile = ScenarioConversationProfiles.forScenario(restaurant);
    final text = ScenarioSystemInstructions.forScenario(
      scenario: restaurant,
      profile: profile,
      levelLabel: 'B1 Intermediate',
    );

    expect(text, contains('friendly restaurant employee'));
    expect(text, contains('Scenario ID: restaurant'));
    expect(text, contains('Order with confidence'));
    expect(text, contains('B1 Intermediate'));
    expect(text, contains(profile.partnerRole));
    expect(text, isNot(contains('job interview')));
  });

  test('non-restaurant scenarios get distinct default instructions', () {
    const travel = ScenarioItem(
      title: 'Travel',
      description: 'Explore without limits',
      meta: '10 min · Travel',
      iconAsset: AppAssets.plane,
    );
    final profile = ScenarioConversationProfiles.forScenario(travel);
    final text = ScenarioSystemInstructions.forScenario(
      scenario: travel,
      profile: profile,
      levelLabel: 'A2',
    );

    expect(text, contains(profile.partnerRole));
    expect(text, contains('Explore without limits'));
    expect(text, isNot(contains('friendly restaurant employee')));
  });
}
