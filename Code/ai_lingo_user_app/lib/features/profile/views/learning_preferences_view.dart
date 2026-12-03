import 'package:ai_lingo_user_app/core/theme/app_colors.dart';
import 'package:ai_lingo_user_app/core/theme/app_dimensions.dart';
import 'package:ai_lingo_user_app/core/theme/app_font_sizes.dart';
import 'package:ai_lingo_user_app/core/theme/app_text_styles.dart';
import 'package:ai_lingo_user_app/features/profile/services/learning_preferences_storage.dart';
import 'package:ai_lingo_user_app/features/profile/viewmodels/learner_profile_cubit.dart';
import 'package:ai_lingo_user_app/features/profile/viewmodels/learner_profile_state.dart';
import 'package:ai_lingo_user_app/features/profile/widgets/profile_components.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class LearningPreferencesView extends StatefulWidget {
  const LearningPreferencesView({super.key});

  @override
  State<LearningPreferencesView> createState() =>
      _LearningPreferencesViewState();
}

class _LearningPreferencesViewState extends State<LearningPreferencesView> {
  bool _saving = false;
  bool _hydrated = false;

  @override
  void initState() {
    super.initState();
    _hydrateFromStorage();
  }

  Future<void> _hydrateFromStorage() async {
    try {
      final prefs = await LearningPrefsStorage.load();
      if (!mounted || _hydrated) return;
      final cubit = context.read<LearnerProfileCubit>();
      cubit.updateStudyGoal(prefs.goal);
      cubit.updateDailyGoal('${prefs.dailyMinutes} min');
      // Sync topics one by one without wiping unknown ones prematurely.
      for (final topic in [
        'Technology',
        'Business',
        'Science',
        'Travel',
        'Health',
        'Culture',
        'Everyday life',
      ]) {
        final selected = prefs.topics.contains(topic);
        final currently = cubit.state.profile.topics.contains(topic);
        if (selected != currently) cubit.toggleTopic(topic);
      }
      cubit.updateDailyReminderTime(_formatReminder(prefs));
      setState(() => _hydrated = true);
    } catch (_) {
      if (mounted) setState(() => _hydrated = true);
    }
  }

  String _formatReminder(LearningPrefs prefs) {
    final h12 = prefs.reminderHour % 12 == 0 ? 12 : prefs.reminderHour % 12;
    final mm = prefs.reminderMinute.toString().padLeft(2, '0');
    final suffix = prefs.reminderHour >= 12 ? 'PM' : 'AM';
    const options = [
      '07:00 AM',
      '08:00 AM',
      '09:00 AM',
      '06:00 PM',
      '08:00 PM',
    ];
    final padded = '${h12.toString().padLeft(2, '0')}:$mm $suffix';
    final plain = '$h12:$mm $suffix';
    if (options.contains(padded)) return padded;
    if (options.contains(plain)) return plain;
    return options.first;
  }

  int _parseMinutes(String dailyGoal) {
    return int.tryParse(dailyGoal.replaceAll(RegExp(r'[^0-9]'), '')) ?? 15;
  }

  (int hour, int minute) _parseReminder(String label) {
    final match = RegExp(
      r'(\d{1,2}):(\d{2})\s*(AM|PM)',
      caseSensitive: false,
    ).firstMatch(label);
    if (match == null) return (8, 0);
    var hour = int.tryParse(match.group(1)!) ?? 8;
    final minute = int.tryParse(match.group(2)!) ?? 0;
    final suffix = match.group(3)!.toUpperCase();
    if (suffix == 'PM' && hour < 12) hour += 12;
    if (suffix == 'AM' && hour == 12) hour = 0;
    return (hour, minute);
  }

  Future<void> _save(LearnerProfileCubit cubit) async {
    if (_saving) return;
    setState(() => _saving = true);
    final p = cubit.state.profile;
    final reminder = _parseReminder(p.dailyReminderTime);
    try {
      await LearningPrefsStorage.save(
        LearningPrefs(
          goal: p.studyGoal,
          dailyMinutes: _parseMinutes(p.dailyGoal),
          topics: p.topics,
          reminderHour: reminder.$1,
          reminderMinute: reminder.$2,
        ),
      );
      cubit.saveProfile();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Preferences saved')),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not save. Check your connection.'),
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<LearnerProfileCubit, LearnerProfileState>(
      builder: (context, state) {
        final p = state.profile;
        final cubit = context.read<LearnerProfileCubit>();
        final goals = ['15 min', '30 min', '60 min'];

        return ProfilePage(
          title: 'Learning Preferences',
          child: ProfileBody(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'A learning routine that fits your life. Make your learning experience better.',
                  style: AppTextStyles.bodySecondary.copyWith(height: 1.45),
                ),
                const SizedBox(height: AppDimensions.spaceLg),
                const SectionTitle('English level'),
                const SizedBox(height: AppDimensions.spaceSm),
                ProfileDropdown(
                  value: const [
                    'Beginner',
                    'Intermediate',
                    'Advanced',
                  ].contains(p.language)
                      ? p.language
                      : 'Intermediate',
                  options: const [
                    'Beginner',
                    'Intermediate',
                    'Advanced',
                  ],
                  onChanged: cubit.updateLanguage,
                ),
                const SizedBox(height: AppDimensions.spaceLg),
                const SectionTitle('Main learning goal'),
                const SizedBox(height: AppDimensions.spaceSm),
                ProfileDropdown(
                  value: p.studyGoal,
                  options: const [
                    'Improve my skills',
                    'Prepare for exams',
                    'Career development',
                    'Speak confidently in everyday life',
                  ],
                  onChanged: cubit.updateStudyGoal,
                ),
                const SizedBox(height: AppDimensions.spaceLg),
                const SectionTitle('Daily practice goal'),
                const SizedBox(height: AppDimensions.spaceSm),
                Row(
                  children: [
                    for (var i = 0; i < goals.length; i++) ...[
                      if (i > 0) const SizedBox(width: 8),
                      Expanded(
                        child: _GoalChip(
                          label: goals[i],
                          selected: p.dailyGoal == goals[i],
                          onTap: () => cubit.updateDailyGoal(goals[i]),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: AppDimensions.spaceLg),
                const SectionTitle('Daily reminder'),
                const SizedBox(height: AppDimensions.spaceSm),
                ProfileCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: AppColors.primaryLight,
                              borderRadius: BorderRadius.circular(
                                AppDimensions.radiusMd,
                              ),
                            ),
                            child: const Center(
                              child: SvgAssetIcon(
                                'bell',
                                size: 18,
                                color: AppColors.primary,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Daily practice reminder',
                                  style: AppTextStyles.cardTitle
                                      .copyWith(fontSize: 13),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Get a friendly reminder to keep your streak.',
                                  style: AppTextStyles.meta,
                                ),
                              ],
                            ),
                          ),
                          Switch.adaptive(
                            value: p.dailyReminderEnabled,
                            onChanged: cubit.toggleDailyReminder,
                            activeThumbColor: AppColors.white,
                            activeTrackColor: AppColors.primary,
                          ),
                        ],
                      ),
                      if (p.dailyReminderEnabled) ...[
                        const Divider(
                          height: 20,
                          color: AppColors.indicatorInactive,
                        ),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Reminder time',
                                style: AppTextStyles.meta,
                              ),
                            ),
                            SizedBox(
                              width: 128,
                              child: ProfileDropdown(
                                value: p.dailyReminderTime,
                                options: const [
                                  '07:00 AM',
                                  '08:00 AM',
                                  '09:00 AM',
                                  '06:00 PM',
                                  '08:00 PM',
                                ],
                                onChanged: cubit.updateDailyReminderTime,
                                fontSize: AppFontSizes.font11,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: AppDimensions.spaceLg),
                const SectionTitle('Topics you enjoy'),
                const SizedBox(height: AppDimensions.spaceSm),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final value in const [
                      'Technology',
                      'Business',
                      'Science',
                      'Travel',
                      'Health',
                      'Culture',
                    ])
                      FilterChip(
                        label: Text(
                          value,
                          style: TextStyle(
                            fontSize: AppFontSizes.font11,
                            fontWeight: FontWeight.w600,
                            color: p.topics.contains(value)
                                ? AppColors.primary
                                : AppColors.textPrimary,
                          ),
                        ),
                        selected: p.topics.contains(value),
                        onSelected: (_) => cubit.toggleTopic(value),
                        selectedColor: AppColors.primaryLight,
                        backgroundColor: AppColors.white,
                        checkmarkColor: AppColors.primary,
                        side: BorderSide(
                          color: p.topics.contains(value)
                              ? AppColors.primary
                              : AppColors.indicatorInactive,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(
                            AppDimensions.radiusSm,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: AppDimensions.spaceLg),
                const ProfileInfoBanner(
                  title: 'Your AI adapts with you',
                  body:
                      'We use your preferences to personalize your learning journey and recommend content that matches your goals.',
                ),
                const SizedBox(height: 22),
                PrimaryButton(
                  label: 'Save Preferences',
                  isLoading: _saving,
                  onPressed: () => _save(cubit),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _GoalChip extends StatelessWidget {
  const _GoalChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppDimensions.radiusMd),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          height: 44,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? AppColors.primaryLight : AppColors.white,
            borderRadius: BorderRadius.circular(AppDimensions.radiusMd),
            border: Border.all(
              color: selected ? AppColors.primary : AppColors.indicatorInactive,
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: AppFontSizes.font12,
              fontWeight: FontWeight.w600,
              color: selected ? AppColors.primary : AppColors.textPrimary,
            ),
          ),
        ),
      ),
    );
  }
}
