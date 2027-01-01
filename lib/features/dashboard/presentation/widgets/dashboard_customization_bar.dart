import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/services/encrypted_backup_service.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/lifeos_widgets.dart';
import '../../../academic/data/academic_notes_repository.dart';
import '../../../academic/data/academic_repository.dart';
import '../../../learning_engine/data/learning_engine.dart';
import '../../../projects/data/projects_repository.dart';
import '../../../quick_capture/data/quick_capture_repository.dart';
import '../../../quick_capture/presentation/quick_capture_dialog.dart';
import '../../data/dashboard_layout_provider.dart';

class DashboardCustomizationBar extends ConsumerWidget {
  const DashboardCustomizationBar({
    super.key,
    required this.editing,
    required this.onToggleEdit,
  });

  final bool editing;
  final VoidCallback onToggleEdit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final layoutAsync = ref.watch(dashboardLayoutProvider);
    final layout = layoutAsync.value;
    final surfaces = LifeOsSurfaceColors.of(context);

    return Row(
      children: [
        if (layout != null)
          Expanded(
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final ctx in layout.availableContexts)
                  ChoiceChip(
                    label: Text(ctx),
                    selected: layout.layoutName == ctx,
                    onSelected: (_) => ref
                        .read(dashboardLayoutProvider.notifier)
                        .switchContext(ctx),
                  ),
              ],
            ),
          )
        else
          const Spacer(),
        SecondaryButton(
          onPressed: onToggleEdit,
          icon: editing ? LifeOsIcons.check : LifeOsIcons.sliders,
          child: Text(editing ? 'Done Customizing' : 'Customize'),
        ),
        if (editing && layout != null) ...[
          const SizedBox(width: 8),
          GhostButton(
            onPressed: () {
              showDialog<void>(
                context: context,
                builder: (_) => _DashboardLayoutEditorDialog(layout: layout),
              );
            },
            child: Text(
              'Arrange Widgets',
              style: LifeOsTokens.label(color: surfaces.accentPrimary),
            ),
          ),
        ],
      ],
    );
  }
}

class _DashboardLayoutEditorDialog extends ConsumerStatefulWidget {
  const _DashboardLayoutEditorDialog({required this.layout});

  final DashboardLayoutState layout;

  @override
  ConsumerState<_DashboardLayoutEditorDialog> createState() =>
      _DashboardLayoutEditorDialogState();
}

class _DashboardLayoutEditorDialogState
    extends ConsumerState<_DashboardLayoutEditorDialog> {
  late List<DashboardWidgetConfig> _items;

  @override
  void initState() {
    super.initState();
    _items = List<DashboardWidgetConfig>.from(widget.layout.widgets);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Customize "${widget.layout.layoutName}"'),
      content: SizedBox(
        width: 480,
        height: 400,
        child: ReorderableListView.builder(
          itemCount: _items.length,
          onReorder: (oldIndex, newIndex) {
            setState(() {
              if (newIndex > oldIndex) newIndex -= 1;
              final item = _items.removeAt(oldIndex);
              _items.insert(newIndex, item);
            });
          },
          itemBuilder: (context, index) {
            final item = _items[index];
            return ListTile(
              key: ValueKey(item.id.id),
              leading: Checkbox(
                value: item.visible,
                onChanged: (v) {
                  setState(() {
                    _items[index] = item.copyWith(visible: v ?? true);
                  });
                },
              ),
              title: Text(item.id.title),
              subtitle: Text('Width: ${item.span == 2 ? 'Full' : 'Half'}'),
              trailing: IconButton(
                tooltip: 'Toggle width',
                icon: Icon(
                  item.span == 2 ? LifeOsIcons.grid : LifeOsIcons.layers,
                  size: 16,
                ),
                onPressed: () {
                  setState(() {
                    _items[index] =
                        item.copyWith(span: item.span == 2 ? 1 : 2);
                  });
                },
              ),
            );
          },
        ),
      ),
      actions: [
        GhostButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        PrimaryButton(
          onPressed: () async {
            await ref
                .read(dashboardLayoutProvider.notifier)
                .saveWidgets(_items);
            if (context.mounted) Navigator.of(context).pop();
          },
          child: const Text('Save Layout'),
        ),
      ],
    );
  }
}

/// Compact ecosystem row for Dashboard: Focus & XP, Quick Capture Inbox,
/// Active Projects, Recent Knowledge/Library, and Backup Status.
class DashboardEcosystemStrip extends ConsumerWidget {
  const DashboardEcosystemStrip({super.key, required this.visibleIds});

  final Set<DashboardWidgetId> visibleIds;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final surfaces = LifeOsSurfaceColors.of(context);
    final stats = ref.watch(learningStatsSummaryProvider);
    final inbox = ref.watch(inboxItemsStreamProvider).value ?? const [];
    final projects = (ref.watch(projectsStreamProvider).value ?? const [])
        .where((p) => p.status.name == 'active')
        .toList();
    final notes = ref.watch(academicNotesStreamProvider).value ?? const [];
    final resources =
        ref.watch(academicResourcesProvider).value ?? const [];
    final backups = ref.watch(backupHistoryStreamProvider).value ?? const [];

    final cards = <Widget>[];

    if (visibleIds.contains(DashboardWidgetId.focusLauncher)) {
      cards.add(
        DashboardCard(
          title: 'Focus & Study Garden',
          subtitle: 'Level ${stats.level} · ${stats.totalXp} XP',
          icon: LifeOsIcons.timer,
          iconColor: LifeOsTokens.highlightCyan,
          action: SecondaryButton(
            onPressed: () => context.go('/study-center'),
            child: const Text('Focus Room'),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              LinearProgressIndicator(
                value: stats.xpForNextLevel > 0
                    ? stats.xpInCurrentLevel / stats.xpForNextLevel
                    : 0,
              ),
              const SizedBox(height: 8),
              Text(
                '${stats.unlockedAchievementCount} achievements · '
                '${stats.masteredTopicsCount} mastered topics · '
                '${stats.totalExercisesSolved} exercises',
                style: LifeOsTokens.caption(color: surfaces.textMuted),
              ),
            ],
          ),
        ),
      );
    }

    if (visibleIds.contains(DashboardWidgetId.quickCaptureInbox)) {
      cards.add(
        DashboardCard(
          title: 'Quick Capture Inbox',
          subtitle: '${inbox.length} items waiting for triage',
          icon: LifeOsIcons.inbox,
          iconColor: LifeOsTokens.primary,
          action: SecondaryButton(
            onPressed: () => showQuickCaptureDialog(context),
            child: const Text('Capture'),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (inbox.isEmpty)
                Text(
                  'Inbox clear. Press Ctrl+Shift+N anytime to capture.',
                  style: LifeOsTokens.caption(color: surfaces.textMuted),
                )
              else
                for (final item in inbox.take(2))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text(
                      '• ${item.title}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: LifeOsTokens.bodySmall(
                        color: surfaces.textMuted,
                      ),
                    ),
                  ),
              const SizedBox(height: 4),
              GhostButton(
                onPressed: () => showQuickCaptureInboxDialog(context),
                child: const Text('Open Inbox →'),
              ),
            ],
          ),
        ),
      );
    }

    if (visibleIds.contains(DashboardWidgetId.activeProjects)) {
      cards.add(
        DashboardCard(
          title: 'Active Projects',
          subtitle: '${projects.length} in progress',
          icon: LifeOsIcons.projects,
          iconColor: LifeOsTokens.warning,
          action: GhostButton(
            onPressed: () => context.go('/projects'),
            child: const Text('All'),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (projects.isEmpty)
                Text(
                  'No active projects.',
                  style: LifeOsTokens.caption(color: surfaces.textMuted),
                )
              else
                for (final p in projects.take(3))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text(
                      '• ${p.name}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: LifeOsTokens.bodySmall(
                        color: surfaces.textMuted,
                      ),
                    ),
                  ),
            ],
          ),
        ),
      );
    }

    if (visibleIds.contains(DashboardWidgetId.recentKnowledge)) {
      cards.add(
        DashboardCard(
          title: 'Knowledge & Library',
          subtitle: '${notes.length} notes · ${resources.length} resources',
          icon: LifeOsIcons.academic,
          iconColor: LifeOsTokens.accentAcademic,
          action: GhostButton(
            onPressed: () => context.go('/academic'),
            child: const Text('Open'),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (notes.isEmpty && resources.isEmpty)
                Text(
                  'Start building your Zettelkasten vault or Personal Library.',
                  style: LifeOsTokens.caption(color: surfaces.textMuted),
                )
              else
                for (final n in notes.take(2))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text(
                      'Note: ${n.title}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: LifeOsTokens.bodySmall(
                        color: surfaces.textMuted,
                      ),
                    ),
                  ),
            ],
          ),
        ),
      );
    }

    if (visibleIds.contains(DashboardWidgetId.backupStatus)) {
      final latest = backups.isNotEmpty ? backups.first : null;
      cards.add(
        DashboardCard(
          title: 'Backup & Data Safety',
          subtitle: latest == null
              ? 'No encrypted snapshot yet'
              : '${latest.destination.toUpperCase()} · ${latest.status}',
          icon: LifeOsIcons.shieldCheck,
          iconColor:
              latest?.status == 'failed' ? LifeOsTokens.error : LifeOsTokens.success,
          action: GhostButton(
            onPressed: () => context.go('/settings'),
            child: const Text('Backup Center'),
          ),
          child: Text(
            latest == null
                ? 'Create an encrypted local or private GitHub backup in System.'
                : 'Latest: ${latest.fileName} (${(latest.sizeBytes / 1024).toStringAsFixed(1)} KB)',
            style: LifeOsTokens.caption(color: surfaces.textMuted),
          ),
        ),
      );
    }

    if (cards.isEmpty) return const SizedBox.shrink();

    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 760;
        const gap = LifeOsTokens.spaceMd;
        final w = wide ? (constraints.maxWidth - gap) / 2 : null;
        if (!wide) {
          return Column(
            children: [
              for (int i = 0; i < cards.length; i++) ...[
                if (i > 0) const SizedBox(height: gap),
                cards[i],
              ],
            ],
          );
        }
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final c in cards) SizedBox(width: w, child: c),
          ],
        );
      },
    );
  }
}
