import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'app_buttons.dart';

/// Sleek command-style search field.
class SearchField extends StatelessWidget {
  const SearchField({
    super.key,
    this.controller,
    this.focusNode,
    this.hintText = 'Search LifeOS...',
    this.onChanged,
    this.onSubmitted,
    this.autofocus = false,
    this.readOnly = false,
    this.onTap,
    this.trailing,
  });

  final TextEditingController? controller;
  final FocusNode? focusNode;
  final String hintText;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final bool autofocus;
  final bool readOnly;
  final VoidCallback? onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final surfaces = LifeOsSurfaceColors.of(context);

    return TextField(
      controller: controller,
      focusNode: focusNode,
      autofocus: autofocus,
      readOnly: readOnly,
      onTap: onTap,
      onChanged: onChanged,
      onSubmitted: onSubmitted,
      style: theme.textTheme.bodyMedium,
      decoration: InputDecoration(
        hintText: hintText,
        isDense: true,
        prefixIcon: Icon(
          LifeOsIcons.search,
          size: 14.5,
          color: surfaces.textMuted,
        ),
        suffixIcon: trailing,
        filled: true,
        fillColor: surfaces.canvasBackground.withValues(alpha: 0.7),
        contentPadding: const EdgeInsetsDirectional.symmetric(
          horizontal: 12,
          vertical: 10,
        ),
        border: OutlineInputBorder(
          borderRadius: LifeOsTokens.borderRadius(LifeOsTokens.radiusSm),
          borderSide: BorderSide(color: surfaces.subtleBorder, width: 1),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: LifeOsTokens.borderRadius(LifeOsTokens.radiusSm),
          borderSide: BorderSide(color: surfaces.subtleBorder, width: 1),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: LifeOsTokens.borderRadius(LifeOsTokens.radiusSm),
          borderSide: BorderSide(
            color: surfaces.accentPrimary.withValues(alpha: 0.75),
            width: 1.2,
          ),
        ),
      ),
    );
  }
}

/// Restrained neutral filter chip with subtle indigo selection state.
class LifeOsFilterChip extends StatelessWidget {
  const LifeOsFilterChip({
    super.key,
    required this.label,
    this.selected = false,
    this.onSelected,
    this.icon,
  });

  final String label;
  final bool selected;
  final ValueChanged<bool>? onSelected;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final surfaces = LifeOsSurfaceColors.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return FilterChip(
      label: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(
              icon,
              size: 12.5,
              color: selected ? surfaces.accentPrimary : surfaces.textMuted,
            ),
            const SizedBox(width: 5),
          ],
          Text(
            label,
            style: LifeOsTokens.label(
              color: selected
                  ? Theme.of(context).colorScheme.onSurface
                  : surfaces.textMuted,
              weight: selected
                  ? LifeOsTokens.weightMedium
                  : LifeOsTokens.weightRegular,
              size: 12,
            ),
          ),
        ],
      ),
      selected: selected,
      onSelected: onSelected,
      showCheckmark: false,
      backgroundColor: Colors.transparent,
      selectedColor: isDark
          ? const Color(0x16FFFFFF)
          : surfaces.accentPrimary.withValues(alpha: 0.12),
      side: BorderSide(
        color: selected ? surfaces.softBorder : surfaces.subtleBorder,
        width: 1,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: LifeOsTokens.borderRadius(LifeOsTokens.radiusSm),
      ),
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: 6,
        vertical: 2,
      ),
    );
  }
}

/// Crisp modal dialog frame.
class CustomDialog extends StatelessWidget {
  const CustomDialog({
    super.key,
    required this.child,
    this.title,
    this.subtitle,
    this.icon,
    this.actions,
    this.maxWidth = 520,
  });

  final Widget child;
  final String? title;
  final String? subtitle;
  final IconData? icon;
  final List<Widget>? actions;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final surfaces = LifeOsSurfaceColors.of(context);

    return Dialog(
      backgroundColor: surfaces.cardBackground,
      surfaceTintColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(LifeOsTokens.spaceLg),
      shape: RoundedRectangleBorder(
        borderRadius: LifeOsTokens.borderRadius(LifeOsTokens.radiusXl),
        side: BorderSide(color: surfaces.softBorder, width: 1),
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (title != null) ...[
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(
                  20,
                  18,
                  14,
                  14,
                ),
                child: Row(
                  children: [
                    if (icon != null) ...[
                      Icon(icon, size: 17, color: surfaces.accentPrimary),
                      const SizedBox(width: 10),
                    ],
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(title!, style: theme.textTheme.titleLarge),
                          if (subtitle != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 2),
                              child: Text(
                                subtitle!,
                                style: LifeOsTokens.caption(
                                  color: surfaces.textMuted,
                                  size: 12,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    LifeOsIconButton(
                      icon: LifeOsIcons.close,
                      tooltip: 'Close',
                      size: 30,
                      iconSize: 15,
                      onPressed: () => Navigator.of(context).maybePop(),
                    ),
                  ],
                ),
              ),
              Divider(height: 1, color: surfaces.subtleBorder),
            ],
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsetsDirectional.all(20),
                child: child,
              ),
            ),
            if (actions != null && actions!.isNotEmpty) ...[
              Divider(height: 1, color: surfaces.subtleBorder),
              Padding(
                padding: const EdgeInsetsDirectional.symmetric(
                  horizontal: 20,
                  vertical: 14,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    for (int i = 0; i < actions!.length; i++) ...[
                      if (i > 0) const SizedBox(width: 8),
                      actions![i],
                    ],
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Minimal bottom sheet shell.
class LifeOsBottomSheet extends StatelessWidget {
  const LifeOsBottomSheet({
    super.key,
    required this.child,
    this.title,
    this.subtitle,
    this.isScrollable = true,
  });

  final Widget child;
  final String? title;
  final String? subtitle;
  final bool isScrollable;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final surfaces = LifeOsSurfaceColors.of(context);

    return Container(
      decoration: BoxDecoration(
        color: surfaces.cardBackground,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(LifeOsTokens.radiusXl),
        ),
        border: Border(
          top: BorderSide(color: surfaces.softBorder, width: 1),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 8),
            Center(
              child: Container(
                width: 32,
                height: 3.5,
                decoration: BoxDecoration(
                  color: surfaces.softBorder,
                  borderRadius:
                      LifeOsTokens.borderRadius(LifeOsTokens.radiusFull),
                ),
              ),
            ),
            if (title != null) ...[
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(20, 14, 20, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title!, style: theme.textTheme.titleLarge),
                    if (subtitle != null)
                      Text(
                        subtitle!,
                        style: LifeOsTokens.caption(color: surfaces.textMuted),
                      ),
                  ],
                ),
              ),
              Divider(height: 1, color: surfaces.subtleBorder),
            ],
            if (isScrollable)
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsetsDirectional.all(16),
                  child: child,
                ),
              )
            else
              Padding(
                padding: const EdgeInsetsDirectional.all(16),
                child: child,
              ),
          ],
        ),
      ),
    );
  }
}

/// Calm, compact empty state (no giant wasted vertical blocks).
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.actionLabel,
    this.onAction,
    this.iconColor,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final surfaces = LifeOsSurfaceColors.of(context);
    final accent = iconColor ?? surfaces.textMuted;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 340),
        child: Padding(
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: 16,
            vertical: 20,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 22, color: accent),
              const SizedBox(height: 10),
              Text(
                title,
                style: theme.textTheme.titleSmall,
                textAlign: TextAlign.center,
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 4),
                Text(
                  subtitle!,
                  style: LifeOsTokens.caption(
                    color: surfaces.textMuted,
                    size: 12,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
              if (actionLabel != null && onAction != null) ...[
                const SizedBox(height: 14),
                PrimaryButton(
                  onPressed: onAction,
                  icon: LifeOsIcons.add,
                  child: Text(actionLabel!),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Subtle shimmer loading placeholder.
class LoadingSkeleton extends StatefulWidget {
  const LoadingSkeleton({
    super.key,
    this.width = double.infinity,
    this.height = 16,
    this.borderRadius,
  });

  final double width;
  final double height;
  final BorderRadius? borderRadius;

  @override
  State<LoadingSkeleton> createState() => _LoadingSkeletonState();
}

class _LoadingSkeletonState extends State<LoadingSkeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final surfaces = LifeOsSurfaceColors.of(context);
    final radius =
        widget.borderRadius ?? LifeOsTokens.borderRadius(LifeOsTokens.radiusSm);

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final offset = -1.5 + (_controller.value * 3.0);
        return Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            borderRadius: radius,
            gradient: LinearGradient(
              begin: Alignment(offset - 0.6, 0),
              end: Alignment(offset + 0.6, 0),
              colors: [
                surfaces.cardBackground,
                surfaces.cardElevated,
                surfaces.cardBackground,
              ],
            ),
          ),
        );
      },
    );
  }
}
