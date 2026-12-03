import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';

class ProgressLevelCaption extends StatelessWidget {
  const ProgressLevelCaption({
    super.key,
    required this.caption,
    this.isLoading = false,
  });

  final String caption;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Text(
        isLoading ? 'Loading learning profile…' : caption,
        textAlign: TextAlign.center,
        style: const TextStyle(
          color: AppColors.textSecondary,
          fontSize: 10,
        ),
      ),
    );
  }
}
