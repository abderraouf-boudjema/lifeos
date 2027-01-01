import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/routing/app_route.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/lifeos_widgets.dart';
import '../../features/academic/data/academic_notes_repository.dart';
import '../../features/academic/data/academic_repository.dart';
import '../../features/learning_engine/data/learning_engine.dart';
import '../../features/projects/data/projects_repository.dart';
import '../../features/quick_capture/data/quick_capture_repository.dart';
import '../../features/quick_capture/presentation/quick_capture_dialog.dart';
import '../../features/study_center/data/study_center_providers.dart';
import '../../features/tasks/data/tasks_providers.dart';
import '../../l10n/app_localizations.dart';

enum PaletteFilter {
  all('All'),
  commands('Commands'),
  tasks('Tasks'),
  notes('Notes'),
  library('Library'),
  projects('Projects'),
  topics('Topics');

  const PaletteFilter(this.label);
  final String label;
}

class _PaletteEntry {
  const _PaletteEntry({
    required this.title,
    required this.subtitle,
    required this.category,
    required this.icon,
    required this.accent,
    required this.onActivate,
  });

  final String title;
  final String subtitle;
  final PaletteFilter category;
  final IconData icon;
  final Color accent;
  final VoidCallback onActivate;
}

/// Unified Universal Search (Ctrl+K) and Command Palette (Ctrl+P).
Future<void> showLifeOsCommandPalette(
  BuildContext context, {
  required ValueChanged<AppDestination> onSelectDestination,
  PaletteFilter initialFilter = PaletteFilter.all,
}) {
  return showDialog<void>(
    context: context,
    builder: (_) => _CommandPaletteDialog(
      onSelectDestination: onSelectDestination,
      initialFilter: initialFilter,
    ),
  );
}

class _CommandPaletteDialog extends ConsumerStatefulWidget {
  const _CommandPaletteDialog({
    required this.onSelectDestination,
    required this.initialFilter,
  });

  final ValueChanged<AppDestination> onSelectDestination;
  final PaletteFilter initialFilter;

  @override
  ConsumerState<_CommandPaletteDialog> createState() =>
      _CommandPaletteDialogState();
}

class _CommandPaletteDialogState extends ConsumerState<_CommandPaletteDialog> {
  final _queryController = TextEditingController();
  late PaletteFilter _filter = widget.initialFilter;
  int _selectedIndex = 0;

  @override
  void dispose() {
    _queryController.dispose();
    super.dispose();
  }

  List<_PaletteEntry> _buildEntries(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final query = _queryController.text.trim().toLowerCase();
    final entries = <_PaletteEntry>[];

    void closeAndGo(AppDestination dest) {
      Navigator.of(context).pop();
      widget.onSelectDestination(dest);
    }

    // 1. Commands & Destinations
    final commands = <_PaletteEntry>[
      _PaletteEntry(
        title: 'Start Focus Session',
        subtitle: 'Open Focus Room in Study Center',
        category: PaletteFilter.commands,
        icon: LifeOsIcons.timer,
        accent: LifeOsTokens.highlightCyan,
        onActivate: () => closeAndGo(AppDestination.studyCenter),
      ),
      _PaletteEntry(
        title: 'Quick Capture → Inbox',
        subtitle: 'Capture an idea, task, link, or research observation',
        category: PaletteFilter.commands,
        icon: LifeOsIcons.sparkles,
        accent: LifeOsTokens.primary,
        onActivate: () {
          Navigator.of(context).pop();
          showQuickCaptureDialog(context);
        },
      ),
      _PaletteEntry(
        title: 'Open Capture Inbox',
        subtitle: 'Triage captured items into tasks or notes',
        category: PaletteFilter.commands,
        icon: LifeOsIcons.inbox,
        accent: LifeOsTokens.secondary,
        onActivate: () {
          Navigator.of(context).pop();
          showQuickCaptureInboxDialog(context);
        },
      ),
      _PaletteEntry(
        title: 'Open Backup Center',
        subtitle: 'Encrypted local & private GitHub backup',
        category: PaletteFilter.commands,
        icon: LifeOsIcons.locked,
        accent: LifeOsTokens.highlightCyan,
        onActivate: () => closeAndGo(AppDestination.settings),
      ),
      _PaletteEntry(
        title: 'Open Today\'s Schedule',
        subtitle: 'Calendar & time blocks',
        category: PaletteFilter.commands,
        icon: LifeOsIcons.calendar,
        accent: LifeOsTokens.primary,
        onActivate: () => closeAndGo(AppDestination.calendar),
      ),
      _PaletteEntry(
        title: 'Open Knowledge & Constellation',
        subtitle: 'Obsidian-style Vault, Knowledge World & Constellation',
        category: PaletteFilter.commands,
        icon: LifeOsIcons.academic,
        accent: LifeOsTokens.accentAcademic,
        onActivate: () => closeAndGo(AppDestination.academic),
      ),
      for (final dest in AppDestination.values)
        _PaletteEntry(
          title: 'Go to ${dest.label(l10n)}',
          subtitle: dest.summary,
          category: PaletteFilter.commands,
          icon: dest.icon,
          accent: LifeOsTokens.primary,
          onActivate: () => closeAndGo(dest),
        ),
    ];

    entries.addAll(commands);

    // 2. Tasks
    final tasks = ref.watch(tasksStreamProvider).value ?? const [];
    for (final t in tasks) {
      entries.add(
        _PaletteEntry(
          title: t.title,
          subtitle: 'Task · ${t.priority.label} · ${t.status.label}',
          category: PaletteFilter.tasks,
          icon: LifeOsIcons.tasks,
          accent: LifeOsTokens.primary,
          onActivate: () => closeAndGo(AppDestination.tasks),
        ),
      );
    }

    // 3. Knowledge Notes
    final notes = ref.watch(academicNotesStreamProvider).value ?? const [];
    for (final n in notes) {
      entries.add(
        _PaletteEntry(
          title: n.title,
          subtitle: 'Note · ${n.noteType.label}',
          category: PaletteFilter.notes,
          icon: LifeOsIcons.fileText,
          accent: LifeOsTokens.accentAcademic,
          onActivate: () => closeAndGo(AppDestination.academic),
        ),
      );
    }

    // 4. Personal Library Resources
    final resources = ref.watch(academicResourcesProvider).value ?? const [];
    for (final r in resources) {
      entries.add(
        _PaletteEntry(
          title: r.title,
          subtitle: 'Library · ${r.resourceType.name} · ${r.status.name}',
          category: PaletteFilter.library,
          icon: LifeOsIcons.quran,
          accent: LifeOsTokens.secondary,
          onActivate: () => closeAndGo(AppDestination.academic),
        ),
      );
    }

    // 5. Projects
    final projects = ref.watch(projectsStreamProvider).value ?? const [];
    for (final p in projects) {
      entries.add(
        _PaletteEntry(
          title: p.name,
          subtitle: 'Project · ${p.status.name}',
          category: PaletteFilter.projects,
          icon: LifeOsIcons.projects,
          accent: LifeOsTokens.warning,
          onActivate: () => closeAndGo(AppDestination.projects),
        ),
      );
    }

    // 6. Study Subjects & Knowledge World Topics
    final subjects = ref.watch(studySubjectsStreamProvider).value ?? const [];
    for (final s in subjects) {
      entries.add(
        _PaletteEntry(
          title: s.name,
          subtitle: 'Study Subject${s.code != null ? ' · ${s.code}' : ''}',
          category: PaletteFilter.topics,
          icon: LifeOsIcons.academic,
          accent: LifeOsTokens.highlightCyan,
          onActivate: () => closeAndGo(AppDestination.studyCenter),
        ),
      );
    }

    final topics = ref.watch(studyTopicsStreamProvider).value ?? const [];
    for (final tp in topics) {
      entries.add(
        _PaletteEntry(
          title: tp.title,
          subtitle: 'Topic · ${tp.masteryState} · ${tp.exercisesSolved} exercises',
          category: PaletteFilter.topics,
          icon: LifeOsIcons.compass,
          accent: LifeOsTokens.success,
          onActivate: () => closeAndGo(AppDestination.studyCenter),
        ),
      );
    }

    // 7. Achievements & Inbox
    final achievements =
        ref.watch(userAchievementsStreamProvider).value ?? const [];
    for (final a in achievements) {
      entries.add(
        _PaletteEntry(
          title: a.title,
          subtitle: 'Achievement · ${a.category} (+${a.xpReward} XP)',
          category: PaletteFilter.commands,
          icon: LifeOsIcons.star,
          accent: LifeOsTokens.warning,
          onActivate: () => closeAndGo(AppDestination.studyCenter),
        ),
      );
    }

    final inbox = ref.watch(inboxItemsStreamProvider).value ?? const [];
    for (final item in inbox) {
      entries.add(
        _PaletteEntry(
          title: item.title,
          subtitle: 'Inbox · ${item.captureType}',
          category: PaletteFilter.notes,
          icon: LifeOsIcons.inbox,
          accent: LifeOsTokens.highlightCyan,
          onActivate: () {
            Navigator.of(context).pop();
            showQuickCaptureInboxDialog(context);
          },
        ),
      );
    }

    return entries.where((e) {
      if (_filter != PaletteFilter.all && e.category != _filter) return false;
      if (query.isEmpty) return true;
      return e.title.toLowerCase().contains(query) ||
          e.subtitle.toLowerCase().contains(query);
    }).take(40).toList(growable: false);
  }

  @override
  Widget build(BuildContext context) {
    final surfaces = LifeOsSurfaceColors.of(context);
    final results = _buildEntries(context);
    final safeIndex =
        results.isEmpty ? 0 : _selectedIndex.clamp(0, results.length - 1);

    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.arrowDown): () {
          if (results.isEmpty) return;
          setState(() => _selectedIndex = (safeIndex + 1) % results.length);
        },
        const SingleActivator(LogicalKeyboardKey.arrowUp): () {
          if (results.isEmpty) return;
          setState(
            () => _selectedIndex =
                (safeIndex - 1 + results.length) % results.length,
          );
        },
        const SingleActivator(LogicalKeyboardKey.enter): () {
          if (results.isNotEmpty) {
            results[safeIndex].onActivate();
          }
        },
      },
      child: Dialog(
        backgroundColor: surfaces.cardElevated,
        shape: RoundedRectangleBorder(
          borderRadius: LifeOsTokens.borderRadius(LifeOsTokens.radiusLg),
          side: BorderSide(color: surfaces.softBorder),
        ),
        child: SizedBox(
          width: 640,
          height: 500,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(16, 14, 16, 8),
                child: TextField(
                  controller: _queryController,
                  autofocus: true,
                  onChanged: (_) => setState(() => _selectedIndex = 0),
                  decoration: const InputDecoration(
                    prefixIcon: Icon(LifeOsIcons.search, size: 18),
                    hintText:
                        'Search tasks, notes, library, projects, topics, or run a command...',
                  ),
                ),
              ),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsetsDirectional.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    for (final f in PaletteFilter.values) ...[
                      ChoiceChip(
                        label: Text(f.label),
                        selected: _filter == f,
                        onSelected: (_) => setState(() {
                          _filter = f;
                          _selectedIndex = 0;
                        }),
                      ),
                      const SizedBox(width: 6),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Divider(height: 1, color: surfaces.subtleBorder),
              Expanded(
                child: results.isEmpty
                    ? const EmptyState(
                        icon: LifeOsIcons.search,
                        title: 'No matching results',
                        subtitle: 'Try another keyword or switch filter.',
                      )
                    : ListView.builder(
                        padding: const EdgeInsetsDirectional.all(8),
                        itemCount: results.length,
                        itemBuilder: (context, idx) {
                          final entry = results[idx];
                          final selected = idx == safeIndex;
                          return InkWell(
                            borderRadius: LifeOsTokens.borderRadius(
                              LifeOsTokens.radiusSm,
                            ),
                            onTap: entry.onActivate,
                            child: Container(
                              padding: const EdgeInsetsDirectional.symmetric(
                                horizontal: 12,
                                vertical: 9,
                              ),
                              decoration: BoxDecoration(
                                color: selected
                                    ? LifeOsTokens.primarySoft
                                    : Colors.transparent,
                                borderRadius: LifeOsTokens.borderRadius(
                                  LifeOsTokens.radiusSm,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    entry.icon,
                                    size: 16,
                                    color: entry.accent,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          entry.title,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: LifeOsTokens.label(
                                            color: Theme.of(context)
                                                .colorScheme
                                                .onSurface,
                                          ),
                                        ),
                                        Text(
                                          entry.subtitle,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: LifeOsTokens.caption(
                                            color: surfaces.textMuted,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (selected)
                                    Text(
                                      '↵',
                                      style: LifeOsTokens.caption(
                                        color: LifeOsTokens.primary,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
              ),
              Divider(height: 1, color: surfaces.subtleBorder),
              Padding(
                padding:
                    const EdgeInsetsDirectional.symmetric(horizontal: 14, vertical: 8),
                child: Text(
                  '↑↓ Navigate · ↵ Open · Esc Close · Ctrl+K Search · Ctrl+Shift+N Quick Capture',
                  style: LifeOsTokens.caption(color: surfaces.textMuted),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
