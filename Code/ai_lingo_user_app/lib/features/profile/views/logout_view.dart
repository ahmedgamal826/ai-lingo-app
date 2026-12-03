import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_text_styles.dart';
import '../viewmodels/learner_profile_cubit.dart';
import '../widgets/profile_components.dart';

class LogoutView extends StatelessWidget {
  const LogoutView({super.key});

  @override
  Widget build(BuildContext context) => ProfilePage(
        title: 'Logout',
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    color: AppColors.primaryLight,
                    borderRadius:
                        BorderRadius.circular(AppDimensions.radiusLg),
                  ),
                  child: const SvgAssetIcon(
                    'log-out',
                    color: AppColors.primary,
                    size: 26,
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  'Ready to take a break?',
                  style: AppTextStyles.greeting.copyWith(fontSize: 18),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppDimensions.spaceSm),
                Text(
                  'You can log out safely and continue learning anytime.',
                  textAlign: TextAlign.center,
                  style: AppTextStyles.bodySecondary,
                ),
                const SizedBox(height: AppDimensions.spaceXl),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: OutlinedButton(
                    onPressed: () {
                      context.read<LearnerProfileCubit>().logout();
                      Navigator.popUntil(context, (r) => r.isFirst);
                    },
                    style: OutlinedButton.styleFrom(
                      backgroundColor: AppColors.errorLight,
                      side: BorderSide.none,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(
                          AppDimensions.radiusMd,
                        ),
                      ),
                    ),
                    child: Text(
                      'Logout',
                      style: AppTextStyles.cardTitle.copyWith(
                        color: AppColors.danger,
                        fontSize: 14,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                PrimaryButton(
                  label: 'Keep Learning',
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          ),
        ),
      );
}
