import 'dart:ui';

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Ultra-clean deep charcoal canvas with a whisper-subtle indigo ambient wash
/// near the top edge (Linear / Raycast aesthetic — zero grid noise or neon).
class AtmosphericBackground extends StatelessWidget {
  const AtmosphericBackground({
    super.key,
    required this.child,
    this.showGrid = false,
  });

  final Widget child;
  final bool showGrid;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surfaces = LifeOsSurfaceColors.of(context);

    return DecoratedBox(
      decoration: BoxDecoration(color: surfaces.canvasBackground),
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (isDark)
            Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      center: const Alignment(0.0, -1.15),
                      radius: 1.05,
                      colors: [
                        LifeOsTokens.primary.withValues(alpha: 0.055),
                        LifeOsTokens.primary.withValues(alpha: 0.0),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          child,
        ],
      ),
    );
  }
}

/// Restrained frosted glass surface for navigation bars and overlays.
class GlassSurface extends StatelessWidget {
  const GlassSurface({
    super.key,
    required this.child,
    this.padding,
    this.borderRadius,
    this.borderColor,
    this.borderWidth = 1,
    this.blurSigma = 16,
    this.useBlur = true,
    this.gradient,
    this.color,
    this.shadows,
  });

  final Widget child;
  final EdgeInsetsGeometry? padding;
  final BorderRadius? borderRadius;
  final Color? borderColor;
  final double borderWidth;
  final double blurSigma;
  final bool useBlur;
  final Gradient? gradient;
  final Color? color;
  final List<BoxShadow>? shadows;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surfaces = LifeOsSurfaceColors.of(context);
    final radius =
        borderRadius ?? LifeOsTokens.borderRadius(LifeOsTokens.radiusLg);

    final inner = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? (gradient == null ? surfaces.glassFill : null),
        gradient: gradient ?? (isDark ? LifeOsGradients.glassSurface : null),
        borderRadius: radius,
        border: Border.all(
          color: borderColor ?? surfaces.glassBorder,
          width: borderWidth,
        ),
        boxShadow: shadows,
      ),
      child: child,
    );

    return ClipRRect(
      borderRadius: radius,
      child: useBlur
          ? BackdropFilter(
              filter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
              child: inner,
            )
          : inner,
    );
  }
}

/// Tonal surface container with whisper-thin hairline border and restrained
/// hover lift (Linear / Raycast style — minimal shadows, zero glow spam).
class ElevatedCard extends StatefulWidget {
  const ElevatedCard({
    super.key,
    required this.child,
    this.padding,
    this.borderRadius,
    this.color,
    this.borderColor,
    this.hoverBorderColor,
    this.gradient,
    this.shadows,
    this.onTap,
    this.onLongPress,
    this.semanticLabel,
    this.isLocked = false,
  });

  final Widget child;
  final EdgeInsetsGeometry? padding;
  final BorderRadius? borderRadius;
  final Color? color;
  final Color? borderColor;
  final Color? hoverBorderColor;
  final Gradient? gradient;
  final List<BoxShadow>? shadows;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final String? semanticLabel;
  final bool isLocked;

  @override
  State<ElevatedCard> createState() => _ElevatedCardState();
}

class _ElevatedCardState extends State<ElevatedCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surfaces = LifeOsSurfaceColors.of(context);
    final isInteractive = widget.onTap != null || widget.onLongPress != null;
    final radius =
        widget.borderRadius ?? LifeOsTokens.borderRadius(LifeOsTokens.radiusLg);

    final baseBorder = widget.borderColor ?? surfaces.subtleBorder;
    final activeBorder = widget.hoverBorderColor ?? surfaces.softBorder;

    final content = widget.padding != null
        ? Padding(padding: widget.padding!, child: widget.child)
        : widget.child;

    final card = AnimatedContainer(
      duration: LifeOsTokens.animFast,
      curve: LifeOsTokens.curveStandard,
      decoration: BoxDecoration(
        color: widget.gradient == null
            ? (widget.color ??
                (_hovered && isInteractive
                    ? surfaces.cardElevated
                    : surfaces.cardBackground))
            : null,
        gradient: widget.gradient,
        borderRadius: radius,
        border: Border.all(
          color: _hovered && isInteractive ? activeBorder : baseBorder,
          width: 1,
        ),
        boxShadow: widget.shadows ??
            (isDark
                ? null
                : const [
                    BoxShadow(
                      color: Color(0x0A0F172A),
                      blurRadius: 10,
                      offset: Offset(0, 2),
                    ),
                  ]),
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: isInteractive
            ? Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: widget.onTap,
                  onLongPress: widget.onLongPress,
                  borderRadius: radius,
                  hoverColor: Colors.white.withValues(alpha: isDark ? 0.02 : 0),
                  splashColor:
                      surfaces.accentPrimary.withValues(alpha: 0.08),
                  highlightColor: Colors.transparent,
                  child: content,
                ),
              )
            : content,
      ),
    );

    final interactive = isInteractive
        ? MouseRegion(
            cursor: SystemMouseCursors.click,
            onEnter: (_) => setState(() => _hovered = true),
            onExit: (_) => setState(() => _hovered = false),
            child: card,
          )
        : card;

    if (widget.semanticLabel != null) {
      return Semantics(
        label: widget.semanticLabel,
        button: isInteractive,
        child: interactive,
      );
    }

    return interactive;
  }
}

/// Compact pill badge for status labels, XP deltas, and categories.
class StatusBadge extends StatelessWidget {
  const StatusBadge({
    super.key,
    required this.label,
    required this.color,
  });

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: LifeOsTokens.borderRadius(LifeOsTokens.radiusFull),
        border: Border.all(color: color.withValues(alpha: 0.35), width: 0.8),
      ),
      child: Text(
        label,
        style: LifeOsTokens.caption(
          color: color,
          size: 10.5,
          weight: LifeOsTokens.weightSemibold,
        ),
      ),
    );
  }
}
