import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../constants/app_assets.dart';
import '../theme/app_colors.dart';
import '../theme/app_dimensions.dart';

/// Canonical back control matching the Restaurant Conversation AppBar.
///
/// Visual contract:
/// - `AppAssets.arrowLeft` SVG
/// - icon size [AppDimensions.navIconSize] (21)
/// - 48×48 circular touch target
/// - left inset 8, intended for AppBar `leadingWidth: 56`
class AppBackButton extends StatelessWidget {
  const AppBackButton({
    super.key,
    this.onPressed,
    this.tooltip = 'Back',
  });

  /// Defaults to [Navigator.maybePop].
  final VoidCallback? onPressed;
  final String tooltip;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Padding(
        padding: const EdgeInsets.only(left: 8),
        child: Material(
          color: Colors.transparent,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onPressed ?? () => Navigator.of(context).maybePop(),
            splashColor: AppColors.primary.withValues(alpha: 0.16),
            highlightColor: AppColors.primaryLight.withValues(alpha: 0.7),
            child: SizedBox(
              width: 48,
              height: 48,
              child: Center(
                child: SvgPicture.asset(
                  AppAssets.arrowLeft,
                  width: AppDimensions.navIconSize,
                  height: AppDimensions.navIconSize,
                  fit: BoxFit.contain,
                  alignment: Alignment.center,
                  colorFilter: const ColorFilter.mode(
                    AppColors.textPrimary,
                    BlendMode.srcIn,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
