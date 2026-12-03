import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../core/constants/app_assets.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_font_sizes.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/app_back_button.dart';
import '../widgets/custom_app_bar.dart';
import '../widgets/custom_button.dart';
import '../widgets/custom_drop_down_menu.dart';
import '../widgets/custom_text_field.dart';
import '../widgets/custom_card.dart';

/// Shared page background matching Home / Practice / Vocabulary / Progress.
const Color kProfilePageBackground = Color(0xFFF7F8FC);

class ProfilePage extends StatelessWidget {
  const ProfilePage({
    super.key,
    required this.title,
    required this.child,
    this.back = true,
    this.actions,
  });

  final String title;
  final Widget child;
  final bool back;
  final List<Widget>? actions;

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: kProfilePageBackground,
        appBar: CustomAppBar(
          backgroundColor: AppColors.white,
          centerTitle: false,
          title: title,
          leadingWidth: back ? 56 : null,
          titleSpacing: back ? AppDimensions.spaceMd : null,
          leading: back ? const AppBackButton() : null,
          actions: actions ??
              (title == 'Profile'
                  ? [
                      IconButton(
                        tooltip: 'Notifications',
                        onPressed: () => Navigator.pushNamed(
                          context,
                          '/profile/notifications',
                        ),
                        icon: const SvgAssetIcon(
                          'bell',
                          size: AppDimensions.iconMd,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ]
                  : null),
        ),
        body: SafeArea(child: child),
      );
}

class ProfileBody extends StatelessWidget {
  const ProfileBody({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.fromLTRB(20, 16, 20, 24),
  });

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) =>
      SingleChildScrollView(padding: padding, child: child);
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.trailing});

  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Expanded(
            child: Text(
              text,
              style: AppTextStyles.sectionTitle.copyWith(fontSize: 14),
            ),
          ),
          ?trailing,
        ],
      );
}

class ProfileCard extends StatelessWidget {
  const ProfileCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
  });

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => CustomCard(
        padding: padding,
        backgroundColor: AppColors.white,
        borderRadius: BorderRadius.circular(AppDimensions.radiusLg),
        border: Border.all(color: AppColors.indicatorInactive),
        elevation: AppDimensions.elevationNone,
        child: child,
      );
}

class PrimaryButton extends StatelessWidget {
  const PrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.assetIcon,
    this.isLoading = false,
  });

  final String label;
  final VoidCallback onPressed;
  final IconData? icon;
  final String? assetIcon;
  final bool isLoading;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: double.infinity,
        child: CustomDarkButton(
          width: double.infinity,
          onTap: isLoading ? null : onPressed,
          text: isLoading ? 'Please wait…' : label,
          leading: isLoading
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppColors.white,
                  ),
                )
              : assetIcon != null
                  ? SvgAssetIcon(
                      assetIcon!,
                      size: AppDimensions.iconSm,
                      color: AppColors.white,
                    )
                  : icon != null
                      ? Icon(
                          icon,
                          size: AppDimensions.iconSm,
                          color: AppColors.white,
                        )
                      : null,
        ),
      );
}

class ProfileInputStyle {
  static const double height = AppDimensions.textFieldHeight;
  static const double radius = AppDimensions.radiusMd;

  static InputDecoration decoration({
    String? hintText,
    Widget? suffixIcon,
    EdgeInsetsGeometry contentPadding = const EdgeInsets.symmetric(
      horizontal: AppDimensions.paddingMd,
      vertical: AppDimensions.spaceMd,
    ),
  }) {
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(radius),
      borderSide: const BorderSide(color: AppColors.indicatorInactive, width: 1),
    );
    return InputDecoration(
      hintText: hintText,
      isDense: true,
      filled: true,
      fillColor: AppColors.white,
      contentPadding: contentPadding,
      suffixIcon: suffixIcon,
      suffixIconConstraints: const BoxConstraints(minWidth: 34, minHeight: 34),
      border: border,
      enabledBorder: border,
      disabledBorder: border,
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(radius),
        borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
      ),
    );
  }
}

class ProfileDropdown extends StatelessWidget {
  const ProfileDropdown({
    super.key,
    required this.value,
    required this.options,
    required this.onChanged,
    this.fontSize = AppFontSizes.font12,
  });

  final String value;
  final List<String> options;
  final ValueChanged<String> onChanged;
  final double fontSize;

  @override
  Widget build(BuildContext context) => CustomDropDownMenu<String>(
        items: options,
        value: options.contains(value) ? value : options.first,
        itemLabel: (item) => item,
        onChanged: (next) {
          if (next != null) onChanged(next);
        },
        fontSize: fontSize,
        height: ProfileInputStyle.height,
      );
}

class ProfileField extends StatelessWidget {
  const ProfileField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.hint,
    this.readOnly = false,
    this.maxLines = 1,
  });

  final String label, value;
  final String? hint;
  final ValueChanged<String> onChanged;
  final bool readOnly;
  final int maxLines;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: AppTextStyles.cardTitle.copyWith(fontSize: 13),
          ),
          const SizedBox(height: AppDimensions.spaceSm),
          CustomTextField(
            label: label,
            initialValue: value,
            readOnly: readOnly,
            maxLines: maxLines,
            onChanged: onChanged,
            textStyle: const TextStyle(
              fontSize: AppFontSizes.font13,
              color: AppColors.textPrimary,
              fontWeight: FontWeight.w500,
            ),
            inputDecoration: ProfileInputStyle.decoration(
              hintText: hint,
              suffixIcon: readOnly
                  ? const Padding(
                      padding: EdgeInsets.all(AppDimensions.spaceSm),
                      child: SvgAssetIcon(
                        'key-round',
                        size: AppDimensions.iconSm,
                        color: AppColors.textSecondary,
                      ),
                    )
                  : null,
            ),
          ),
        ],
      );
}

class AvatarCircle extends StatelessWidget {
  const AvatarCircle({super.key, required this.initials, this.size = 64});

  final String initials;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: AppColors.primarySoft,
          shape: BoxShape.circle,
          border: Border.all(color: AppColors.primaryLight, width: 3),
        ),
        child: Text(
          initials,
          style: TextStyle(
            color: AppColors.primary,
            fontWeight: FontWeight.w700,
            fontSize: size * 0.30,
            fontFamily: AppTextStyles.fontFamily,
          ),
        ),
      );
}

class MenuTile extends StatelessWidget {
  const MenuTile({
    super.key,
    this.icon,
    this.assetIcon,
    this.assetPath,
    required this.title,
    required this.onTap,
    this.subtitle,
    this.iconSize = 20,
    this.iconContainerSize = 40,
  });

  final IconData? icon;
  final String? assetIcon;
  final String? assetPath;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;
  final double iconSize;
  final double iconContainerSize;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppDimensions.radiusMd),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Row(
            children: [
              Container(
                width: iconContainerSize,
                height: iconContainerSize,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppColors.primaryLight,
                  borderRadius: BorderRadius.circular(AppDimensions.radiusMd),
                ),
                child: assetPath != null
                    ? SvgPicture.asset(
                        assetPath!,
                        width: iconSize,
                        height: iconSize,
                        colorFilter: const ColorFilter.mode(
                          AppColors.primary,
                          BlendMode.srcIn,
                        ),
                      )
                    : assetIcon != null
                        ? SvgAssetIcon(
                            assetIcon!,
                            size: iconSize,
                            color: AppColors.primary,
                          )
                        : Icon(
                            icon ?? Icons.circle_outlined,
                            size: iconSize,
                            color: AppColors.primary,
                          ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: AppTextStyles.cardTitle.copyWith(fontSize: 13),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 3),
                      Text(
                        subtitle!,
                        style: AppTextStyles.meta,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ],
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                size: 22,
                color: AppColors.textSecondary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Segmented control used by Complaints / Notifications filters.
class ProfileSegmentedTabs extends StatelessWidget {
  const ProfileSegmentedTabs({
    super.key,
    required this.labels,
    required this.selectedIndex,
    required this.onChanged,
  });

  final List<String> labels;
  final int selectedIndex;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(AppDimensions.radiusMd),
        border: Border.all(color: AppColors.indicatorInactive),
      ),
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++) ...[
            if (i > 0) const SizedBox(width: 4),
            Expanded(
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius:
                      BorderRadius.circular(AppDimensions.radiusSm),
                  onTap: () => onChanged(i),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    alignment: Alignment.center,
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    decoration: BoxDecoration(
                      color: i == selectedIndex
                          ? AppColors.primaryLight
                          : Colors.transparent,
                      borderRadius:
                          BorderRadius.circular(AppDimensions.radiusSm),
                    ),
                    child: Text(
                      labels[i],
                      style: TextStyle(
                        fontSize: AppFontSizes.font12,
                        fontWeight: FontWeight.w600,
                        color: i == selectedIndex
                            ? AppColors.primary
                            : AppColors.textSecondary,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class ProfileInfoBanner extends StatelessWidget {
  const ProfileInfoBanner({
    super.key,
    required this.title,
    required this.body,
    this.icon = 'sparkles',
  });

  final String title;
  final String body;
  final String icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.primaryLight,
        borderRadius: BorderRadius.circular(AppDimensions.radiusMd),
        border: Border.all(color: AppColors.primarySoft),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: SvgAssetIcon(icon, size: 16, color: AppColors.primary),
          ),
          const SizedBox(width: AppDimensions.spaceMd),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTextStyles.cardTitle.copyWith(fontSize: 13),
                ),
                const SizedBox(height: 4),
                Text(
                  body,
                  style: AppTextStyles.bodySecondary.copyWith(height: 1.4),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class BottomLearnerNav extends StatelessWidget {
  const BottomLearnerNav({super.key, this.selected = 4});
  final int selected;

  @override
  Widget build(BuildContext context) {
    const items = [
      'layout-dashboard',
      'book-open',
      'clipboard-list',
      'trophy',
      'user-round',
    ];
    return Container(
      padding: const EdgeInsets.symmetric(vertical: AppDimensions.spaceSm),
      decoration: const BoxDecoration(
        color: AppColors.white,
        border: Border(top: BorderSide(color: AppColors.indicatorInactive)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: List.generate(
          items.length,
          (i) => SvgAssetIcon(
            items[i],
            size: AppDimensions.iconSm,
            color: i == selected ? AppColors.primary : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }
}

class SvgAssetIcon extends StatelessWidget {
  const SvgAssetIcon(this.name, {super.key, this.size = 18, this.color});

  final String name;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) => SvgPicture.asset(
        AppAssets.icon('$name.svg'),
        width: size * .82,
        height: size * .82,
        colorFilter:
            color == null ? null : ColorFilter.mode(color!, BlendMode.srcIn),
      );
}
