import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';

class CustomText extends StatelessWidget {
  const CustomText(
    this.data, {
    super.key,
    this.style,
    this.color,
    this.fontSize,
    this.fontWeight,
    this.textAlign,
    this.maxLines,
    this.overflow,
    this.softWrap = true,
    this.expandWidth = false,
    this.padding,
  });

  final String data;
  final TextStyle? style;
  final Color? color;
  final double? fontSize;
  final FontWeight? fontWeight;
  final TextAlign? textAlign;
  final int? maxLines;
  final TextOverflow? overflow;
  final bool softWrap;
  /// When true, text takes the full parent width so multi-line copy wraps
  /// inside cards instead of overflowing past the right edge.
  final bool expandWidth;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    final responsiveFontSize =
        fontSize ??
        style?.fontSize ??
        (screenWidth > 600
            ? 16.0
            : screenWidth > 400
            ? 14.0
            : 12.0);

    final resolvedStyle = (style ?? const TextStyle()).copyWith(
      fontFamily: style?.fontFamily ?? 'Inter',
      color: color ?? style?.color ?? AppColors.textPrimary,
      fontSize: responsiveFontSize,
      fontWeight: fontWeight ?? style?.fontWeight,
    );

    final effectiveMaxLines = maxLines ?? (overflow == null ? 3 : null);
    final effectiveOverflow =
        overflow ??
        (effectiveMaxLines == null
            ? TextOverflow.visible
            : TextOverflow.ellipsis);

    Widget text = Text(
      data,
      style: resolvedStyle,
      overflow: effectiveOverflow,
      maxLines: effectiveMaxLines,
      softWrap: softWrap,
      textAlign: textAlign ?? TextAlign.start,
    );

    if (expandWidth) {
      text = SizedBox(width: double.infinity, child: text);
    }

    return Padding(
      padding: padding ?? EdgeInsets.zero,
      child: text,
    );
  }
}
