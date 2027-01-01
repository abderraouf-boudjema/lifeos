import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/routing/app_route.dart';
import '../../core/services/core_providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/theme_mode_provider.dart';
import '../../core/utils/date_key.dart';
import '../../core/widgets/app_buttons.dart';
import '../../core/widgets/app_controls.dart';
import '../../features/academic/data/academic_repository.dart';
import '../../features/calendar/data/calendar_providers.dart';
import '../../features/goals/data/goals_providers.dart';
import '../../features/habits/data/habits_providers.dart';
import '../../features/projects/data/projects_repository.dart';
import '../../features/quick_capture/data/quick_capture_repository.dart';
import '../../features/quick_capture/presentation/quick_capture_dialog.dart';
import '../../features/study_center/data/study_center_providers.dart';
import '../../features/tasks/data/tasks_providers.dart';
import '../../l10n/app_localizations.dart';
import 'command_palette_dialog.dart';

/// Compact Linear/Raycast-style desktop top command bar (54px).
class AppHeader extends ConsumerWidget {
  const AppHeader({
    super.key,
    required this.currentDestination,
    required this.onSelectDestination,
  });

  final AppDestination currentDestination;
  final ValueChanged<AppDestination> onSelectDestination;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final surfaces = LifeOsSurfaceColors.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final now = ref.watch(clockProvider).nowUtc().toLocal();
    final today = dateOnly(now);

    final pendingRequests = ref.watch(pendingChangeRequestsCountProvider);
    final tasks = ref.watch(tasksStreamProvider).value ?? const [];
    final dueTodayTasks = tasks
        .where(
          (t) =>
              t.status.isOpen &&
              t.dueAt != null &&
              !dateOnly(t.dueAt!.toLocal()).isAfter(today),
        )
        .length;
    final inboxCount =
        (ref.watch(inboxItemsStreamProvider).value ?? const []).length;
    final notificationCount = pendingRequests + dueTodayTasks;

    return Container(
      height: LifeOsTokens.headerHeight,
      padding: const EdgeInsetsDirectional.symmetric(horizontal: 20),
      decoration: BoxDecoration(
        color: surfaces.canvasBackground.withValues(alpha: isDark ? 0.85 : 0.95),
        border: Border(
          bottom: BorderSide(color: surfaces.subtleBorder, width: 1),
        ),
      ),
      child: Row(
        children: [
          // Breadcrumb
          Expanded(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  currentDestination.groupLabel(l10n),
                  style: LifeOsTokens.caption(
                    color: surfaces.textMuted,
                    size: 12.5,
                  ),
                ),
                Padding(
                  padding: const EdgeInsetsDirectional.symmetric(horizontal: 7),
                  child: Text(
                    '/',
                    style: LifeOsTokens.caption(
                      color: surfaces.textMuted.withValues(alpha: 0.5),
                      size: 12,
                    ),
                  ),
                ),
                Flexible(
                  child: Text(
                    currentDestination.label(l10n),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: LifeOsTokens.label(
                      color: theme.colorScheme.onSurface,
                      size: 13,
                      weight: LifeOsTokens.weightMedium,
                    ),
                  ),
                ),
              ],
            ),
          ),
          // Clean command palette trigger
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 250),
            child: _SearchTrigger(
              onTap: () => showLifeOsCommandPalette(
                context,
                onSelectDestination: onSelectDestination,
              ),
            ),
          ),
          const SizedBox(width: 8),
          LifeOsIconButton(
            icon: LifeOsIcons.add,
            tooltip: 'Quick Capture (Ctrl+Shift+N)',
            onPressed: () => showQuickCaptureDialog(context),
          ),
          const SizedBox(width: 2),
          LifeOsIconButton(
            icon: LifeOsIcons.inbox,
            tooltip: 'Capture Inbox',
            badgeCount: inboxCount,
            onPressed: () => showQuickCaptureInboxDialog(context),
          ),
          const SizedBox(width: 14),
          // Quiet inline date
          Text(
            DateFormat('EEE, MMM d').format(now),
            style: LifeOsTokens.caption(
              color: surfaces.textMuted,
              size: 12,
            ),
          ),
          const SizedBox(width: 10),
          // Frameless actions
          LifeOsIconButton(
            icon: LifeOsIcons.bell,
            tooltip: 'Notifications',
            badgeCount: notificationCount,
            onPressed: () => showLifeOsNotificationsDialog(
              context,
              onSelectDestination: onSelectDestination,
            ),
          ),
          const SizedBox(width: 2),
          LifeOsIconButton(
            icon: isDark ? LifeOsIcons.sun : LifeOsIcons.moon,
            tooltip: isDark ? 'Switch to light theme' : 'Switch to dark theme',
            onPressed: () {
              ref
                  .read(themeModeProvider.notifier)
                  .setThemeMode(isDark ? ThemeMode.light : ThemeMode.dark);
            },
          ),
        ],
      ),
    );
  }
}

class _SearchTrigger extends StatefulWidget {
  const _SearchTrigger({required this.onTap});

  final VoidCallback onTap;

  @override
  State<_SearchTrigger> createState() => _SearchTriggerState();
}

class _SearchTriggerState extends State<_SearchTrigger> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surfaces = LifeOsSurfaceColors.of(context);

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: Semantics(
          button: true,
          label: 'Open global search',
          child: AnimatedContainer(
            duration: LifeOsTokens.animFast,
            height: 30,
            padding: const EdgeInsetsDirectional.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: isDark
                  ? (_hovered
                      ? const Color(0x10FFFFFF)
                      : const Color(0x08FFFFFF))
                  : surfaces.cardElevated,
              borderRadius: LifeOsTokens.borderRadius(LifeOsTokens.radiusSm),
              border: Border.all(
                color: _hovered ? surfaces.softBorder : surfaces.subtleBorder,
                width: 1,
              ),
            ),
            child: Row(
              children: [
                Icon(
                  LifeOsIcons.search,
                  size: 13,
                  color: surfaces.textMuted,
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    'Search...',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: LifeOsTokens.caption(
                      color: surfaces.textMuted,
                      size: 12,
                    ),
                  ),
                ),
                Text(
                  '⌘K',
                  style: LifeOsTokens.caption(
                    color: surfaces.textMuted.withValues(alpha: 0.75),
                    size: 10.5,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Real global search palette over non-private local records and navigation.
/// Health records are intentionally excluded for privacy.
Future<void> showLifeOsSearchDialog(
  BuildContext context, {
  required ValueChanged<AppDestination> onSelectDestination,
}) {
  return showDialog<void>(
    context: context,
    builder: (dialogContext) => _GlobalSearchDialog(
      onSelectDestination: onSelectDestination,
    ),
  );
}

class _GlobalSearchDialog extends ConsumerStatefulWidget {
  const _GlobalSearchDialog({required this.onSelectDestination});

  final ValueChanged<AppDestination> onSelectDestination;

  @override
  ConsumerState<_GlobalSearchDialog> createState() =>
      _GlobalSearchDialogState();
}

class _GlobalSearchDialogState extends ConsumerState<_GlobalSearchDialog> {
  final _controller = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final surfaces = LifeOsSurfaceColors.of(context);
    final q = _query.trim().toLowerCase();

    final goals = ref.watch(goalsStreamProvider).value ?? const [];
    final tasks = ref.watch(tasksStreamProvider).value ?? const [];
    final habits = ref.watch(habitsStreamProvider).value ?? const [];
    final projects = ref.watch(projectsStreamProvider).value ?? const [];
    final events = ref.watch(calendarEventsStreamProvider).value ?? const [];
    final subjects = ref.watch(academicSubjectsProvider).value ?? const [];
    final studySubjects =
        ref.watch(studySubjectsStreamProvider).value ?? const [];

    final hits = <_SearchHit>[];

    for (final dest in AppDestination.values) {
      final label = dest.label(l10n);
      if (q.isEmpty || label.toLowerCase().contains(q)) {
        hits.add(
          _SearchHit(
            title: label,
            subtitle: dest.groupLabel(l10n),
            icon: dest.icon,
            color: dest.accentColor(surfaces.accentPrimary),
            onTap: () {
              Navigator.of(context).pop();
              widget.onSelectDestination(dest);
            },
          ),
        );
      }
    }

    if (q.isNotEmpty) {
      for (final g in goals.where((g) => g.title.toLowerCase().contains(q))) {
        hits.add(
          _SearchHit(
            title: g.title,
            subtitle: 'Goal · v${g.currentVersion}',
            icon: LifeOsIcons.goals,
            color: surfaces.accentPrimary,
            onTap: () {
              Navigator.of(context).pop();
              context.go('/goals/${g.id}');
            },
          ),
        );
      }
      for (final t in tasks.where((t) => t.title.toLowerCase().contains(q))) {
        hits.add(
          _SearchHit(
            title: t.title,
            subtitle: 'Task · ${t.status.label}',
            icon: LifeOsIcons.tasks,
            color: surfaces.highlightCyan,
            onTap: () {
              Navigator.of(context).pop();
              widget.onSelectDestination(AppDestination.tasks);
            },
          ),
        );
      }
      for (final h in habits.where((h) => h.name.toLowerCase().contains(q))) {
        hits.add(
          _SearchHit(
            title: h.name,
            subtitle: 'Habit',
            icon: LifeOsIcons.habits,
            color: surfaces.success,
            onTap: () {
              Navigator.of(context).pop();
              widget.onSelectDestination(AppDestination.habits);
            },
          ),
        );
      }
      for (final p in projects.where((p) => p.name.toLowerCase().contains(q))) {
        hits.add(
          _SearchHit(
            title: p.name,
            subtitle: 'Project',
            icon: LifeOsIcons.projects,
            color: surfaces.accentSecondary,
            onTap: () {
              Navigator.of(context).pop();
              widget.onSelectDestination(AppDestination.projects);
            },
          ),
        );
      }
      for (final e in events.where((e) => e.title.toLowerCase().contains(q))) {
        hits.add(
          _SearchHit(
            title: e.title,
            subtitle: 'Event',
            icon: LifeOsIcons.calendar,
            color: surfaces.highlightCyan,
            onTap: () {
              Navigator.of(context).pop();
              widget.onSelectDestination(AppDestination.calendar);
            },
          ),
        );
      }
      for (final s in subjects.where((s) => s.name.toLowerCase().contains(q))) {
        hits.add(
          _SearchHit(
            title: s.name,
            subtitle: 'Subject',
            icon: LifeOsIcons.academic,
            color: LifeOsTokens.accentAcademic,
            onTap: () {
              Navigator.of(context).pop();
              widget.onSelectDestination(AppDestination.academic);
            },
          ),
        );
      }
      for (final s
          in studySubjects.where((s) => s.name.toLowerCase().contains(q))) {
        hits.add(
          _SearchHit(
            title: s.name,
            subtitle: s.isArchived
                ? 'Study Subject · Archived'
                : 'Study Subject',
            icon: LifeOsIcons.timer,
            color: LifeOsTokens.highlightCyan,
            onTap: () {
              Navigator.of(context).pop();
              widget.onSelectDestination(AppDestination.studyCenter);
            },
          ),
        );
      }
    }

    return CustomDialog(
      title: 'Quick Search',
      subtitle: 'Navigate or search local records (health excluded)',
      icon: LifeOsIcons.search,
      maxWidth: 520,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SearchField(
            controller: _controller,
            autofocus: true,
            hintText: 'Jump to a screen, goal, task, or project...',
            onChanged: (value) => setState(() => _query = value),
          ),
          const SizedBox(height: 12),
          if (hits.isEmpty)
            const EmptyState(
              icon: LifeOsIcons.search,
              title: 'No matches found',
              subtitle: 'Try a different keyword.',
            )
          else
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 300),
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: hits.length > 20 ? 20 : hits.length,
                itemBuilder: (context, index) {
                  final hit = hits[index];
                  return ListTile(
                    dense: true,
                    contentPadding: const EdgeInsetsDirectional.symmetric(
                      horizontal: 10,
                    ),
                    leading: Icon(hit.icon, size: 15, color: hit.color),
                    title: Text(
                      hit.title,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    trailing: Text(
                      hit.subtitle,
                      style: LifeOsTokens.caption(
                        color: surfaces.textMuted,
                        size: 11,
                      ),
                    ),
                    onTap: hit.onTap,
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}

class _SearchHit {
  const _SearchHit({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
}

/// Real notifications dialog displaying pending goal change requests and due
/// tasks. Health records are strictly excluded.
Future<void> showLifeOsNotificationsDialog(
  BuildContext context, {
  required ValueChanged<AppDestination> onSelectDestination,
}) {
  return showDialog<void>(
    context: context,
    builder: (dialogContext) => _NotificationsDialog(
      onSelectDestination: onSelectDestination,
    ),
  );
}

class _NotificationsDialog extends ConsumerWidget {
  const _NotificationsDialog({required this.onSelectDestination});

  final ValueChanged<AppDestination> onSelectDestination;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final surfaces = LifeOsSurfaceColors.of(context);
    final today = dateOnly(ref.watch(clockProvider).nowUtc().toLocal());

    final requests =
        ref.watch(allChangeRequestsStreamProvider).value ?? const [];
    final pendingRequests = requests
        .where((r) => r.status.name == 'pending')
        .toList(growable: false);

    final tasks = ref.watch(tasksStreamProvider).value ?? const [];
    final dueTasks = tasks
        .where(
          (t) =>
              t.status.isOpen &&
              t.dueAt != null &&
              !dateOnly(t.dueAt!.toLocal()).isAfter(today),
        )
        .toList(growable: false);

    final total = pendingRequests.length + dueTasks.length;

    return CustomDialog(
      title: 'Notifications',
      subtitle: 'Local activity requiring attention',
      icon: LifeOsIcons.bell,
      maxWidth: 460,
      child: total == 0
          ? const EmptyState(
              icon: LifeOsIcons.completed,
              title: 'All clear',
              subtitle: 'No pending change requests or overdue tasks.',
            )
          : Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (pendingRequests.isNotEmpty) ...[
                  Text(
                    'GOAL CHANGE REQUESTS',
                    style: LifeOsTokens.sectionOverline(
                      color: surfaces.textMuted,
                    ),
                  ),
                  const SizedBox(height: 6),
                  for (final req in pendingRequests.take(5))
                    ListTile(
                      dense: true,
                      contentPadding: const EdgeInsetsDirectional.symmetric(
                        horizontal: 8,
                      ),
                      leading: Icon(
                        LifeOsIcons.changeRequest,
                        size: 15,
                        color: surfaces.accentSecondary,
                      ),
                      title: Text(
                        req.reason,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(
                        'Waiting for monthly review',
                        style: LifeOsTokens.caption(color: surfaces.textMuted),
                      ),
                      onTap: () {
                        Navigator.of(context).pop();
                        onSelectDestination(AppDestination.reviews);
                      },
                    ),
                  const SizedBox(height: 12),
                ],
                if (dueTasks.isNotEmpty) ...[
                  Text(
                    'DUE & OVERDUE TASKS',
                    style: LifeOsTokens.sectionOverline(
                      color: surfaces.textMuted,
                    ),
                  ),
                  const SizedBox(height: 6),
                  for (final task in dueTasks.take(6))
                    ListTile(
                      dense: true,
                      contentPadding: const EdgeInsetsDirectional.symmetric(
                        horizontal: 8,
                      ),
                      leading: Icon(
                        LifeOsIcons.pending,
                        size: 15,
                        color: surfaces.warning,
                      ),
                      title: Text(
                        task.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(
                        'Due ${formatDateKey(task.dueAt!.toLocal())}',
                        style: LifeOsTokens.caption(color: surfaces.textMuted),
                      ),
                      onTap: () {
                        Navigator.of(context).pop();
                        onSelectDestination(AppDestination.tasks);
                      },
                    ),
                ],
              ],
            ),
    );
  }
}
