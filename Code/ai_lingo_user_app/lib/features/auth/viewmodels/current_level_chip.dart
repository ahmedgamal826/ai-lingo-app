import 'package:ai_lingo_user_app/features/auth/widgets/custom_card.dart';
import 'package:ai_lingo_user_app/features/profile/services/profile_storge.dart';
import 'package:flutter/material.dart';

/// Shows the saved English level, e.g. "B1 · Intermediate".
/// Put it anywhere (profile header, home card ...). It hides itself when no
/// level is saved and updates by itself when the level changes.
class CurrentLevelChip extends StatefulWidget {
  const CurrentLevelChip({super.key, this.tone = CustomTone.info});

  final CustomTone tone;

  @override
  State<CurrentLevelChip> createState() => _CurrentLevelChipState();
}

class _CurrentLevelChipState extends State<CurrentLevelChip> {
  @override
  void initState() {
    super.initState();
    ProfileStorage.loadLevel();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<SavedLevel?>(
      valueListenable: ProfileStorage.level,
      builder: (context, level, _) {
        if (level == null) return const SizedBox.shrink();
        return CustomStatusBadge(
          label: '${level.code} · ${level.title}',
          tone: widget.tone,
        );
      },
    );
  }
}
