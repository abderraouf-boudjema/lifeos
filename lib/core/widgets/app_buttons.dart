import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Refined high-emphasis action button (Linear-style compact precision).
class PrimaryButton extends StatelessWidget {
  const PrimaryButton({
    super.key,
    required this.child,
    this.onPressed,
    this.icon,
    this.width,
    this.height = 36,
    this.isLoading = false,
    this.isFullWidth = false,
    this.color,
    this.foregroundColor,
  });

  final Widget child;
  final VoidCallback? onPressed;
  final IconData? icon;
  final double? width;
  final double height;
  final bool isLoading;
  final bool isFullWidth;
  final Color? color;
  final Color? foregroundColor;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final bg = color ?? colorScheme.primary;
    final fg = foregroundColor ?? colorScheme.onPrimary;

    return SizedBox(
      width: isFullWidth ? double.infinity : width,
      height: height,
      child: FilledButton(
        onPressed: isLoading ? null : onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: bg,
          foregroundColor: fg,
          disabledBackgroundColor: bg.withValues(alpha: 0.35),
          disabledForegroundColor: fg.withValues(alpha: 0.7),
          elevation: 0,
          padding: const EdgeInsetsDirectional.symmetric(horizontal: 14),
          textStyle: LifeOsTokens.button(color: fg, size: 13),
          shape: RoundedRectangleBorder(
            borderRadius: LifeOsTokens.borderRadius(LifeOsTokens.radiusSm),
          ),
        ),
        child: isLoading
            ? SizedBox(
                height: 14,
                width: 14,
                child: CircularProgressIndicator(
                  strokeWidth: 1.8,
                  valueColor: AlwaysStoppedAnimation<Color>(fg),
                ),
              )
            : Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: 14.5),
                    const SizedBox(width: 6),
                  ],
                  Flexible(child: child),
                ],
              ),
      ),
    );
  }
}

/// Subtle hairline outlined button matching the neutral surface palette.
class SecondaryButton extends StatelessWidget {
  const SecondaryButton({
    super.key,
    required this.child,
    this.onPressed,
    this.icon,
    this.width,
    this.height = 36,
    this.isFullWidth = false,
    this.borderColor,
    this.foregroundColor,
  });

  final Widget child;
  final VoidCallback? onPressed;
  final IconData? icon;
  final double? width;
  final double height;
  final bool isFullWidth;
  final Color? borderColor;
  final Color? foregroundColor;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final surfaces = LifeOsSurfaceColors.of(context);
    final fg = foregroundColor ?? colorScheme.onSurface;

    return SizedBox(
      width: isFullWidth ? double.infinity : width,
      height: height,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          foregroundColor: fg,
          backgroundColor: surfaces.cardBackground,
          side: BorderSide(
            color: borderColor ?? surfaces.softBorder,
            width: 1,
          ),
          padding: const EdgeInsetsDirectional.symmetric(horizontal: 12),
          textStyle: LifeOsTokens.button(color: fg, size: 13),
          shape: RoundedRectangleBorder(
            borderRadius: LifeOsTokens.borderRadius(LifeOsTokens.radiusSm),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 14.5, color: fg),
              const SizedBox(width: 6),
            ],
            Flexible(child: child),
          ],
        ),
      ),
    );
  }
}

/// Low-emphasis inline text button for quiet section actions.
class GhostButton extends StatelessWidget {
  const GhostButton({
    super.key,
    required this.child,
    this.onPressed,
    this.icon,
    this.trailingIcon,
    this.color,
  });

  final Widget child;
  final VoidCallback? onPressed;
  final IconData? icon;
  final IconData? trailingIcon;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final surfaces = LifeOsSurfaceColors.of(context);
    final fg = color ?? surfaces.textMuted;

    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        foregroundColor: fg,
        padding: const EdgeInsetsDirectional.symmetric(
          horizontal: 8,
          vertical: 5,
        ),
        minimumSize: Size.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        textStyle: LifeOsTokens.button(color: fg, size: 12.5),
        shape: RoundedRectangleBorder(
          borderRadius: LifeOsTokens.borderRadius(LifeOsTokens.radiusXs),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13.5, color: fg),
            const SizedBox(width: 5),
          ],
          child,
          if (trailingIcon != null) ...[
            const SizedBox(width: 2),
            Icon(trailingIcon, size: 13.5, color: fg),
          ],
        ],
      ),
    );
  }
}

/// Clean accessible icon button — frameless by default for quiet chrome.
class LifeOsIconButton extends StatelessWidget {
  const LifeOsIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.size = 32,
    this.iconSize = 16,
    this.color,
    this.backgroundColor,
    this.borderColor,
    this.badgeCount = 0,
    this.showBorder = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final double size;
  final double iconSize;
  final Color? color;
  final Color? backgroundColor;
  final Color? borderColor;
  final int badgeCount;
  final bool showBorder;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surfaces = LifeOsSurfaceColors.of(context);
    final fg = color ?? Theme.of(context).colorScheme.onSurfaceVariant;

    final button = SizedBox(
      width: size,
      height: size,
      child: IconButton(
        tooltip: tooltip,
        onPressed: onPressed,
        padding: EdgeInsets.zero,
        iconSize: iconSize,
        color: fg,
        style: IconButton.styleFrom(
          backgroundColor: backgroundColor ?? Colors.transparent,
          hoverColor: isDark
              ? const Color(0x12FFFFFF)
              : const Color(0x0D000000),
          shape: RoundedRectangleBorder(
            borderRadius: LifeOsTokens.borderRadius(LifeOsTokens.radiusSm),
            side: showBorder
                ? BorderSide(
                    color: borderColor ?? surfaces.subtleBorder,
                    width: 1,
                  )
                : BorderSide.none,
          ),
        ),
        icon: Icon(icon, size: iconSize),
      ),
    );

    if (badgeCount <= 0) return button;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        button,
        PositionedDirectional(
          top: 3,
          end: 3,
          child: IgnorePointer(
            child: Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(
                color: surfaces.accentPrimary,
                shape: BoxShape.circle,
                border: Border.all(
                  color: surfaces.canvasBackground,
                  width: 1.4,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
