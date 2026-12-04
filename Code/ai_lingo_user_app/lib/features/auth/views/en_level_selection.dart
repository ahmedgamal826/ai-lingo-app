import 'dart:async';

import 'package:ai_lingo_user_app/core/theme/app_colors.dart';
import 'package:ai_lingo_user_app/features/auth/services/auth_services.dart';
import 'package:ai_lingo_user_app/features/auth/widgets/custom_app_bar.dart';
import 'package:ai_lingo_user_app/features/auth/widgets/custom_button.dart';
import 'package:ai_lingo_user_app/features/auth/widgets/custom_card.dart';
import 'package:ai_lingo_user_app/features/auth/widgets/custom_text.dart';
import 'package:ai_lingo_user_app/features/home/views/main_shell_view.dart';
import 'package:ai_lingo_user_app/features/profile/services/profile_storge.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

class _Level {
  const _Level(this.badge, this.title, this.subtitle);
  final String badge;
  final String title;
  final String subtitle;
}

const _levels = [
  _Level('A1–A2', 'Beginner', 'I know a few words and simple phrases.'),
  _Level('B1', 'Intermediate', 'I can talk about familiar topics.'),
  _Level('B2', 'Upper intermediate', 'I can express ideas and opinions.'),
  _Level('C1–C2', 'Advanced', 'I want to refine my fluency.'),
];

class LevelSelectionScreen extends StatefulWidget {
  const LevelSelectionScreen({super.key, this.isEditing = false});

  /// false: first time after sign up (opens Home when done).
  /// true : opened later from the learning preferences (just goes back).
  final bool isEditing;

  @override
  State<LevelSelectionScreen> createState() => _LevelSelectionScreenState();
}

class _LevelSelectionScreenState extends State<LevelSelectionScreen> {
  int _selected = 1; // Intermediate (as in the design)
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _loadSaved();
  }

  /// Pre-selects the level saved on this device (if any).
  Future<void> _loadSaved() async {
    final code = await ProfileStorage.getLevelCode();
    if (code == null || !mounted) return;
    final index = _levels.indexWhere((l) => l.badge == code);
    if (index != -1) setState(() => _selected = index);
  }

  Future<void> _start() async {
    if (_saving) return;
    final level = _levels[_selected];
    setState(() => _saving = true);
    try {
      // 1) Local copy (SharedPreferences): instant and works offline.
      await ProfileStorage.saveLevel(title: level.title, code: level.badge);

      // 2) Cloud copy (Firestore): not awaited, so a slow connection never
      //    blocks the user. A failure is only logged.
      unawaited(_saveToCloud(level));

      if (!mounted) return;
      if (widget.isEditing) {
        Navigator.pop(context, true); // back to the learning preferences
        return;
      }
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (context) => const MainShellView()),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _saveToCloud(_Level level) async {
    try {
      await AuthService.instance.saveLevel(
        title: level.title,
        code: level.badge,
      );
    } catch (e) {
      debugPrint('Saving the level to Firestore failed: $e');
    }
  }

  Widget _badge(String text, bool selected) {
    return Container(
      width: 36,
      height: 36,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: selected ? AppColors.primary : AppColors.indicatorInactive,
        borderRadius: BorderRadius.circular(10),
      ),
      child: CustomText(
        text: text,
        fontSize: 9,
        fontWeight: FontWeight.w700,
        color: selected ? AppColors.white : AppColors.textSecondary,
        maxLines: 1,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FC),
      body: Column(
        children: [
          AuthAppBar(
            child: const SizedBox(),
            title: widget.isEditing ? 'Learning level' : 'Make it yours',
            subtitle: widget.isEditing ? null : 'ACCOUNT CREATED · LAST STEP',
          ),
          Expanded(
            child: SafeArea(
              top: false,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  return SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        minHeight: constraints.maxHeight,
                      ),
                      child: IntrinsicHeight(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const SizedBox(height: 20),

                            // ---------------- Heading ----------------
                            const CustomText(
                              text: 'Where are you on\nyour English journey?',
                              fontSize: 26,
                              height: 1.4,
                              fontWeight: FontWeight.w700,
                              maxLines: 2,
                            ),
                            const SizedBox(height: 12),
                            const CustomText(
                              text:
                                  'Choose your current level. You can change this anytime in your learning preferences.',
                              fontSize: 13,
                              height: 1.4,
                              color: AppColors.textSecondary,
                              maxLines: 2,
                            ),
                            const SizedBox(height: 16),

                            // ---------------- Level options ----------------
                            for (var i = 0; i < _levels.length; i++) ...[
                              if (i != 0) const SizedBox(height: 16),
                              SizedBox(
                                width: double.infinity,
                                child: CustomCard.selectable(
                                  title: _levels[i].title,
                                  subtitle: _levels[i].subtitle,
                                  selected: i == _selected,
                                  leading: _badge(
                                    _levels[i].badge,
                                    i == _selected,
                                  ),
                                  onTap: () => setState(() => _selected = i),
                                ),
                              ),
                            ],

                            const Spacer(), // Flexible space
                            // ---------------- Button ----------------
                            const SizedBox(height: 24),
                            CustomDarkButton(
                              text: widget.isEditing
                                  ? 'Save'
                                  : 'Start My Journey',
                              icon: widget.isEditing
                                  ? null
                                  : Icons.arrow_forward_rounded,
                              iconTrailing: true,
                              onTap: _start,
                              isLoading: _saving,
                            ),
                            const SizedBox(height: 24),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}
