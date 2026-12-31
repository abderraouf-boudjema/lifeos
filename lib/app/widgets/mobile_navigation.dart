import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/routing/app_route.dart';
import '../../core/services/core_providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/date_key.dart';
import '../../core/widgets/app_buttons.dart';
import '../../core/widgets/app_controls.dart';
import '../../core/widgets/app_surfaces.dart';
import '../../features/goals/data/goals_providers.dart';
import '../../features/tasks/data/tasks_providers.dart';
import '../../l10n/app_localizations.dart';
import 'app_header.dart';
import 'app_sidebar.dart';

/// Compact mobile top header optimized for narrow screens.
class MobileTopBar extends ConsumerWidget {
  const MobileTopBar({
    super.key,
    required this.currentDestination,
    required this.onSelectDestination,
  });

  final AppDestination currentDestination;
  final ValueChanged<AppDestination> onSelectDestination;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final surfaces = LifeOsSurfaceColors.of(context);
    final today = dateOnly(ref.watch(clockProvider).nowUtc().toLocal());
    final pendingRequests = ref.watch(pendingChangeRequestsCountProvider);
    final tasks = ref.watch(tasksStreamProvider).value ?? const [];
    final dueTodayCount = tasks
        .where(
          (t) =>
              t.status.isOpen &&
              t.dueAt != null &&
              !dateOnly(t.dueAt!.toLocal()).isAfter(today),
        )
        .length;

    return Container(
      height: 52,
      padding: const EdgeInsetsDirectional.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: surfaces.canvasBackground.withValues(alpha: 0.9),
        border: Border(
          bottom: BorderSide(color: surfaces.subtleBorder, width: 1),
        ),
      ),
      child: Row(
        children: [
          const LifeOsLogoMark(size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              currentDestination.label(l10n),
              style: LifeOsTokens.heading2(
                color: Theme.of(context).colorScheme.onSurface,
                size: 15,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          LifeOsIconButton(
            icon: LifeOsIcons.search,
            tooltip: 'Search',
            onPressed: () => showLifeOsSearchDialog(
              context,
              onSelectDestination: onSelectDestination,
            ),
          ),
          LifeOsIconButton(
            icon: LifeOsIcons.bell,
            tooltip: 'Notifications',
            badgeCount: pendingRequests + dueTodayCount,
            onPressed: () => showLifeOsNotificationsDialog(
              context,
              onSelectDestination: onSelectDestination,
            ),
          ),
        ],
      ),
    );
  }
}

/// Mobile-first bottom navigation bar with safe-area padding and clean modules
/// bottom sheet.
class MobileNavigation extends StatelessWidget {
  const MobileNavigation({
    super.key,
    required this.currentDestination,
    required this.onSelect,
  });

  final AppDestination currentDestination;
  final ValueChanged<AppDestination> onSelect;

  void _openMoreSheet(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final surfaces = LifeOsSurfaceColors.of(context);
    final secondary = AppDestination.secondaryDestinations;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return LifeOsBottomSheet(
          title: 'Modules & System',
          subtitle: 'All records stay local on this device',
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (int i = 0; i < secondary.length; i++) ...[
                if (i > 0) Divider(height: 1, color: surfaces.subtleBorder),
                _ModuleListRow(
                  destination: secondary[i],
                  label: secondary[i].label(l10n),
                  selected: secondary[i] == currentDestination,
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    onSelect(secondary[i]);
                  },
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final surfaces = LifeOsSurfaceColors.of(context);
    final bottomItems = AppDestination.bottomBarDestinations;
    final bottomIndex = bottomItems.indexOf(currentDestination);
    final selectedIndex = bottomIndex >= 0 ? bottomIndex : bottomItems.length;

    return GlassSurface(
      borderRadius: BorderRadius.zero,
      borderColor: surfaces.subtleBorder,
      blurSigma: 18,
      child: SafeArea(
        top: false,
        child: NavigationBar(
          selectedIndex: selectedIndex,
          onDestinationSelected: (index) {
            if (index < bottomItems.length) {
              onSelect(bottomItems[index]);
            } else {
              _openMoreSheet(context);
            }
          },
          destinations: [
            for (final item in bottomItems)
              NavigationDestination(
                icon: Icon(item.icon),
                selectedIcon: Icon(item.selectedIcon),
                label: item.label(l10n),
                tooltip: item.label(l10n),
              ),
            NavigationDestination(
              icon: const Icon(LifeOsIcons.apps),
              selectedIcon: const Icon(LifeOsIcons.apps),
              label: l10n.navMore,
              tooltip: 'More modules',
            ),
          ],
        ),
      ),
    );
  }
}

class _ModuleListRow extends StatelessWidget {
  const _ModuleListRow({
    required this.destination,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final AppDestination destination;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final surfaces = LifeOsSurfaceColors.of(context);
    final accent = destination.accentColor(surfaces.accentPrimary);

    return ListTile(
      dense: true,
      contentPadding: const EdgeInsetsDirectional.symmetric(
        horizontal: 8,
        vertical: 2,
      ),
      leading: Icon(
        destination.icon,
        size: 18,
        color: selected ? accent : surfaces.textMuted,
      ),
      title: Text(
        label,
        style: LifeOsTokens.bodyMedium(
          color: selected ? theme.colorScheme.onSurface : theme.colorScheme.onSurfaceVariant,
          weight: selected ? LifeOsTokens.weightMedium : LifeOsTokens.weightRegular,
        ),
      ),
      trailing: Icon(
        LifeOsIcons.chevronRight,
        size: 14,
        color: surfaces.textMuted.withValues(alpha: 0.6),
      ),
      onTap: onTap,
    );
  }
}
