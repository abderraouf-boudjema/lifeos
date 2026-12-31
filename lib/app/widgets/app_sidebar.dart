import 'package:flutter/material.dart';

import '../../core/routing/app_route.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_buttons.dart';
import '../../l10n/app_localizations.dart';

/// Refined Linear/Raycast-inspired collapsible desktop sidebar.
class AppSidebar extends StatefulWidget {
  const AppSidebar({
    super.key,
    required this.currentDestination,
    required this.onSelect,
  });

  final AppDestination currentDestination;
  final ValueChanged<AppDestination> onSelect;

  @override
  State<AppSidebar> createState() => _AppSidebarState();
}

class _AppSidebarState extends State<AppSidebar> {
  bool _collapsed = false;

  void _toggle() => setState(() => _collapsed = !_collapsed);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final surfaces = LifeOsSurfaceColors.of(context);
    final width = _collapsed
        ? LifeOsTokens.collapsedSidebarWidth
        : LifeOsTokens.sidebarWidth;

    return AnimatedContainer(
      duration: LifeOsTokens.animNormal,
      curve: LifeOsTokens.curveEmphasis,
      width: width,
      decoration: BoxDecoration(
        color: surfaces.sidebarBackground,
        border: BorderDirectional(
          end: BorderSide(color: surfaces.subtleBorder, width: 1),
        ),
      ),
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _SidebarBrandHeader(
              collapsed: _collapsed,
              onToggle: _toggle,
              appName: l10n.appName,
            ),
            Divider(height: 1, color: surfaces.subtleBorder),
            Expanded(
              child: ListView(
                padding: const EdgeInsetsDirectional.symmetric(
                  horizontal: 10,
                  vertical: 12,
                ),
                children: [
                  _SidebarGroup(
                    title: l10n.navGroupCore,
                    destinations: AppDestination.values
                        .where((d) => d.group == NavGroup.core)
                        .toList(growable: false),
                    selected: widget.currentDestination,
                    collapsed: _collapsed,
                    onSelect: widget.onSelect,
                  ),
                  const SizedBox(height: 14),
                  _SidebarGroup(
                    title: l10n.navGroupModules,
                    destinations: AppDestination.values
                        .where((d) => d.group == NavGroup.modules)
                        .toList(growable: false),
                    selected: widget.currentDestination,
                    collapsed: _collapsed,
                    onSelect: widget.onSelect,
                  ),
                  const SizedBox(height: 14),
                  _SidebarGroup(
                    title: l10n.navGroupGovernance,
                    destinations: AppDestination.values
                        .where((d) => d.group == NavGroup.governance)
                        .toList(growable: false),
                    selected: widget.currentDestination,
                    collapsed: _collapsed,
                    onSelect: widget.onSelect,
                  ),
                ],
              ),
            ),
            Divider(height: 1, color: surfaces.subtleBorder),
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(10, 8, 10, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _SidebarTile(
                    label: AppDestination.settings.label(l10n),
                    icon: AppDestination.settings.icon,
                    accentColor: surfaces.accentPrimary,
                    isSelected:
                        widget.currentDestination == AppDestination.settings,
                    collapsed: _collapsed,
                    onTap: () => widget.onSelect(AppDestination.settings),
                  ),
                  if (!_collapsed)
                    Padding(
                      padding: const EdgeInsetsDirectional.fromSTEB(
                        10,
                        8,
                        8,
                        2,
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 5.5,
                            height: 5.5,
                            decoration: BoxDecoration(
                              color: surfaces.success,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 7),
                          Expanded(
                            child: Text(
                              'Local-first · Offline',
                              overflow: TextOverflow.ellipsis,
                              style: LifeOsTokens.caption(
                                color: surfaces.textMuted,
                                size: 11,
                              ),
                            ),
                          ),
                          Icon(
                            LifeOsIcons.shieldCheck,
                            size: 12.5,
                            color: surfaces.textMuted,
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Official LifeOS emblem using the bundled high-resolution app logo.
class LifeOsLogoMark extends StatelessWidget {
  const LifeOsLogoMark({super.key, this.size = 24});

  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Image.asset(
        'assets/images/lifeos_logo.png',
        width: size,
        height: size,
        filterQuality: FilterQuality.high,
        errorBuilder: (_, _, _) => Container(
          decoration: BoxDecoration(
            gradient: LifeOsGradients.brandAccent,
            borderRadius: LifeOsTokens.borderRadius(size * 0.24),
          ),
        ),
      ),
    );
  }
}

class _SidebarBrandHeader extends StatelessWidget {
  const _SidebarBrandHeader({
    required this.collapsed,
    required this.onToggle,
    required this.appName,
  });

  final bool collapsed;
  final VoidCallback onToggle;
  final String appName;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    if (collapsed) {
      return SizedBox(
        height: LifeOsTokens.headerHeight,
        child: Center(
          child: Tooltip(
            message: 'Expand sidebar',
            child: InkWell(
              onTap: onToggle,
              borderRadius: LifeOsTokens.borderRadius(LifeOsTokens.radiusSm),
              child: const Padding(
                padding: EdgeInsets.all(6),
                child: LifeOsLogoMark(size: 24),
              ),
            ),
          ),
        ),
      );
    }

    return SizedBox(
      height: LifeOsTokens.headerHeight,
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(16, 0, 10, 0),
        child: Row(
          children: [
            const LifeOsLogoMark(size: 22),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                appName,
                style: LifeOsTokens.heading3(
                  color: colorScheme.onSurface,
                  size: 14.5,
                  weight: LifeOsTokens.weightSemibold,
                  letterSpacing: -0.3,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            LifeOsIconButton(
              icon: LifeOsIcons.panelClose,
              tooltip: 'Collapse sidebar',
              onPressed: onToggle,
              size: 28,
              iconSize: 15,
            ),
          ],
        ),
      ),
    );
  }
}

class _SidebarGroup extends StatelessWidget {
  const _SidebarGroup({
    required this.title,
    required this.destinations,
    required this.selected,
    required this.collapsed,
    required this.onSelect,
  });

  final String title;
  final List<AppDestination> destinations;
  final AppDestination selected;
  final bool collapsed;
  final ValueChanged<AppDestination> onSelect;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final surfaces = LifeOsSurfaceColors.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!collapsed)
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(10, 0, 8, 5),
            child: Text(
              title,
              style: LifeOsTokens.caption(
                color: surfaces.textMuted.withValues(alpha: 0.8),
                size: 11,
                weight: LifeOsTokens.weightMedium,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        for (final destination in destinations)
          _SidebarTile(
            label: destination.label(l10n),
            icon: destination.icon,
            accentColor: destination.accentColor(surfaces.accentPrimary),
            isSelected: destination == selected,
            collapsed: collapsed,
            onTap: () => onSelect(destination),
          ),
      ],
    );
  }
}

class _SidebarTile extends StatefulWidget {
  const _SidebarTile({
    required this.label,
    required this.icon,
    required this.accentColor,
    required this.isSelected,
    required this.collapsed,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final Color accentColor;
  final bool isSelected;
  final bool collapsed;
  final VoidCallback onTap;

  @override
  State<_SidebarTile> createState() => _SidebarTileState();
}

class _SidebarTileState extends State<_SidebarTile> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final surfaces = LifeOsSurfaceColors.of(context);
    final selected = widget.isSelected;
    final accent = widget.accentColor;

    final fill = selected
        ? (isDark
            ? const Color(0x13FFFFFF)
            : accent.withValues(alpha: 0.10))
        : (_hovered
            ? (isDark ? const Color(0x09FFFFFF) : const Color(0x08000000))
            : Colors.transparent);

    final tile = MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: LifeOsTokens.animFast,
          curve: LifeOsTokens.curveStandard,
          height: 33,
          margin: const EdgeInsetsDirectional.only(bottom: 1.5),
          padding: EdgeInsetsDirectional.symmetric(
            horizontal: widget.collapsed ? 0 : 10,
          ),
          decoration: BoxDecoration(
            color: fill,
            borderRadius: LifeOsTokens.borderRadius(LifeOsTokens.radiusSm),
          ),
          child: widget.collapsed
              ? Center(
                  child: Icon(
                    widget.icon,
                    size: 16,
                    color: selected
                        ? accent
                        : (_hovered
                            ? theme.colorScheme.onSurface
                            : surfaces.textMuted),
                  ),
                )
              : Row(
                  children: [
                    Icon(
                      widget.icon,
                      size: 15.5,
                      color: selected
                          ? accent
                          : (_hovered
                              ? theme.colorScheme.onSurface
                              : surfaces.textMuted),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        widget.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: LifeOsTokens.bodyMedium(
                          size: 13,
                          weight: selected
                              ? LifeOsTokens.weightMedium
                              : LifeOsTokens.weightRegular,
                          color: selected
                              ? theme.colorScheme.onSurface
                              : (_hovered
                                  ? theme.colorScheme.onSurface
                                  : theme.colorScheme.onSurfaceVariant),
                        ),
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );

    if (widget.collapsed) {
      return Tooltip(
        message: widget.label,
        preferBelow: false,
        child: Semantics(
          label: widget.label,
          selected: selected,
          button: true,
          child: tile,
        ),
      );
    }

    return Semantics(
      label: widget.label,
      selected: selected,
      button: true,
      child: tile,
    );
  }
}
