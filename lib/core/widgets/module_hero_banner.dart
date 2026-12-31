import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Unified subtle hero header banner displaying a bespoke offline-first smoked
/// glass artwork behind module title metadata in dark mode.
///
/// Automatically renders a clean borderless typographic header in light mode.
class ModuleHeroBanner extends StatelessWidget {
  const ModuleHeroBanner({
    super.key,
    required this.assetPath,
    required this.overline,
    required this.title,
    required this.subtitle,
    this.accentColor,
    this.badge,
    this.actions,
    this.footer,
    this.padding = const EdgeInsetsDirectional.fromSTEB(24, 20, 24, 18),
  });

  final String assetPath;
  final String overline;
  final String title;
  final String subtitle;
  final Color? accentColor;
  final Widget? badge;
  final Widget? actions;
  final Widget? footer;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final surfaces = LifeOsSurfaceColors.of(context);
    final accent = accentColor ?? surfaces.accentPrimary;

    final textBlock = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              overline.toUpperCase(),
              style: LifeOsTokens.sectionOverline(
                color: accent,
                size: 10,
              ),
            ),
            ?badge,
          ],
        ),
        const SizedBox(height: 5),
        Text(
          title,
          style: LifeOsTokens.displayLarge(
            color: theme.colorScheme.onSurface,
            size: 26,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          subtitle,
          style: LifeOsTokens.bodySmall(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );

    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (actions != null)
          Wrap(
            spacing: 16,
            runSpacing: 12,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.end,
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 680),
                child: textBlock,
              ),
              actions!,
            ],
          )
        else
          textBlock,
        if (footer != null) ...[
          const SizedBox(height: 14),
          footer!,
        ],
      ],
    );

    if (!isDark) {
      return Padding(
        padding: const EdgeInsetsDirectional.symmetric(vertical: 4),
        child: content,
      );
    }

    return ClipRRect(
      borderRadius: LifeOsTokens.borderRadius(LifeOsTokens.radiusLg),
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0xFF0C0D12),
          borderRadius: LifeOsTokens.borderRadius(LifeOsTokens.radiusLg),
          border: Border.all(color: surfaces.subtleBorder, width: 1),
        ),
        child: Stack(
          children: [
            Positioned.fill(
              child: Opacity(
                opacity: 0.9,
                child: Image.asset(
                  assetPath,
                  fit: BoxFit.cover,
                  alignment: Alignment.centerRight,
                  filterQuality: FilterQuality.medium,
                ),
              ),
            ),
            const Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: AlignmentDirectional.centerStart,
                    end: AlignmentDirectional.centerEnd,
                    stops: [0.0, 0.55, 1.0],
                    colors: [
                      Color(0xEB090A0E),
                      Color(0x9E090A0E),
                      Color(0x28090A0E),
                    ],
                  ),
                ),
              ),
            ),
            Padding(
              padding: padding,
              child: SizedBox(width: double.infinity, child: content),
            ),
          ],
        ),
      ),
    );
  }
}
