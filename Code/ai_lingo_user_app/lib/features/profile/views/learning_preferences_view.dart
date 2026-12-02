import 'package:ai_lingo_user_app/core/theme/app_colors.dart';
import 'package:ai_lingo_user_app/features/auth/services/auth_services.dart';
import 'package:ai_lingo_user_app/features/auth/widgets/custom_text.dart';
import 'package:ai_lingo_user_app/features/profile/services/learning_preferences_storage.dart';
import 'package:ai_lingo_user_app/features/profile/services/profile_storge.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../widgets/profile_components.dart';

const _goals = [
  'Speak confidently in everyday life',
  'Prepare for work or career',
  'Study or exams',
  'Travel with ease',
];
const _minuteOptions = [5, 15, 30];
const _topicOptions = ['Everyday life', 'Travel', 'Career'];

/// (code, title) -> shown as "B1 · Intermediate"
const _levels = [
  ('A1–A2', 'Beginner'),
  ('B1', 'Intermediate'),
  ('B2', 'Upper intermediate'),
  ('C1–C2', 'Advanced'),
];
final _levelOptions = [for (final l in _levels) '${l.$1} · ${l.$2}'];

String _timeLabel(TimeOfDay t) =>
    LearningPrefs(reminderHour: t.hour, reminderMinute: t.minute).reminderLabel;

class LearningPreferencesView extends StatefulWidget {
  const LearningPreferencesView({super.key});

  @override
  State<LearningPreferencesView> createState() =>
      _LearningPreferencesViewState();
}

class _LearningPreferencesViewState extends State<LearningPreferencesView> {
  LearningPrefs _prefs = const LearningPrefs();
  late String _goal = _prefs.goal;
  late int _minutes = _prefs.dailyMinutes;
  late Set<String> _topics = {..._prefs.topics};
  late TimeOfDay _reminder = TimeOfDay(
    hour: _prefs.reminderHour,
    minute: _prefs.reminderMinute,
  );
  late String _level = _levelOptions[1]; // Intermediate until loaded
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    await ProfileStorage.loadLevel();
    final p = await LearningPrefsStorage.load();
    if (!mounted) return;
    final saved = ProfileStorage.level.value;
    setState(() {
      if (saved != null) _level = '${saved.code} · ${saved.title}';
      _prefs = p;
      _goal = p.goal;
      _minutes = p.dailyMinutes;
      _topics = {...p.topics};
      _reminder = TimeOfDay(hour: p.reminderHour, minute: p.reminderMinute);
    });
  }

  /// Reminder choices: every hour 6 AM - 11 PM (+ the saved time if different).
  List<TimeOfDay> get _reminderChoices {
    final list = [for (var h = 6; h <= 23; h++) TimeOfDay(hour: h, minute: 0)];
    if (!list.any((t) => t == _reminder)) list.add(_reminder);
    list.sort((a, b) => (a.hour * 60 + a.minute) - (b.hour * 60 + b.minute));
    return list;
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await LearningPrefsStorage.save(
        LearningPrefs(
          goal: _goal,
          dailyMinutes: _minutes,
          topics: _topics.toList(),
          reminderHour: _reminder.hour,
          reminderMinute: _reminder.minute,
        ),
      );
      // English level: local copy + Firestore (same as the level screen).
      final l = _levels[_levelOptions.indexOf(_level)];
      await ProfileStorage.saveLevel(title: l.$2, code: l.$1);
      await AuthService.instance.saveLevel(title: l.$2, code: l.$1);
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Could not save. Check your connection and try again.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ProfilePage(
      title: 'Learning Preferences',
      child: ProfileBody(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const CustomText(
              text: 'A learning routine that fits your life. Make it yours.',
              fontSize: 12,
              color: AppColors.textSecondary,
              height: 1.4,
            ),
            const SizedBox(height: 20),

            // ---------------- English level ----------------
            const CustomText(
              text: 'English level',
              fontSize: 12,
              fontWeight: FontWeight.w600,
              maxLines: 1,
            ),
            const SizedBox(height: 8),
            ProfileDropdown(
              value: _level,
              options: _levelOptions,
              onChanged: (v) => setState(() => _level = v),
              fontSize: 13,
            ),
            const SizedBox(height: 16),

            // ---------------- Main learning goal ----------------
            const CustomText(
              text: 'Main learning goal',
              fontSize: 12,
              fontWeight: FontWeight.w600,
              maxLines: 1,
            ),
            const SizedBox(height: 8),
            ProfileDropdown(
              value: _goal,
              options: _goals,
              onChanged: (v) => setState(() => _goal = v),
              fontSize: 13,
            ),
            const SizedBox(height: 20),

            // ---------------- Daily practice goal ----------------
            const SectionTitle('Daily practice goal'),
            const SizedBox(height: 12),
            Row(
              children: [
                for (var i = 0; i < _minuteOptions.length; i++) ...[
                  if (i != 0) const SizedBox(width: 8),
                  Expanded(
                    child: _MinutesChip(
                      minutes: _minuteOptions[i],
                      selected: _minuteOptions[i] == _minutes,
                      onTap: () => setState(() => _minutes = _minuteOptions[i]),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 20),

            // ---------------- Topics ----------------
            const SectionTitle('Topics you enjoy'),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final t in _topicOptions)
                  _TopicChip(
                    label: t,
                    selected: _topics.contains(t),
                    onTap: () => setState(() {
                      _topics.contains(t) ? _topics.remove(t) : _topics.add(t);
                    }),
                  ),
              ],
            ),
            const SizedBox(height: 20),

            // ---------------- Daily reminder ----------------
            const CustomText(
              text: 'Daily reminder',
              fontSize: 12,
              fontWeight: FontWeight.w600,
              maxLines: 1,
            ),
            const SizedBox(height: 8),
            ProfileDropdown(
              value: _timeLabel(_reminder),
              options: [for (final t in _reminderChoices) _timeLabel(t)],
              onChanged: (v) => setState(() {
                _reminder = _reminderChoices.firstWhere(
                  (t) => _timeLabel(t) == v,
                  orElse: () => _reminder,
                );
              }),
              fontSize: 13,
            ),
            const SizedBox(height: 16),

            // ---------------- AI banner ----------------
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.primarySoft,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SvgPicture.asset(
                    'assets/icons/sparkles.svg',
                    width: 16,
                    height: 16,
                    colorFilter: const ColorFilter.mode(
                      AppColors.primary,
                      BlendMode.srcIn,
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        CustomText(
                          text: 'Your AI adapts with you',
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          maxLines: 1,
                        ),
                        SizedBox(height: 4),
                        CustomText(
                          text:
                              'Your preferences shape scenario suggestions and conversation difficulty.',
                          fontSize: 10,
                          color: AppColors.textSecondary,
                          height: 1.4,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            PrimaryButton(
              label: _saving ? 'Saving...' : 'Save Preferences',
              onPressed: _save,
            ),
          ],
        ),
      ),
    );
  }
}

class _MinutesChip extends StatelessWidget {
  const _MinutesChip({
    required this.minutes,
    required this.selected,
    required this.onTap,
  });

  final int minutes;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 44,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? AppColors.primary : AppColors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? AppColors.primary : AppColors.indicatorInactive,
          ),
        ),
        child: CustomText(
          text: '$minutes min',
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: selected ? AppColors.white : AppColors.textPrimary,
          maxLines: 1,
        ),
      ),
    );
  }
}

class _TopicChip extends StatelessWidget {
  const _TopicChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? AppColors.primarySoft : AppColors.white,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected
                ? AppColors.primarySoft
                : AppColors.indicatorInactive,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (selected) ...[
              const Icon(Icons.check, size: 11, color: AppColors.primary),
              const SizedBox(width: 4),
            ],
            CustomText(
              text: label,
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: selected ? AppColors.primary : AppColors.textSecondary,
              maxLines: 1,
            ),
          ],
        ),
      ),
    );
  }
}
