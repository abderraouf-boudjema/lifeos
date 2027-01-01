import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/routing/app_route.dart';
import '../../../core/services/core_providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/lifeos_widgets.dart';
import '../data/academic_notes_repository.dart';
import '../data/academic_repository.dart';
import '../domain/academic_models.dart';
import '../domain/academic_note_models.dart';
import '../../learning_engine/presentation/constellation_view.dart';
import 'widgets/personal_library_view.dart';
import 'widgets/zettel_graph_view.dart';
import 'widgets/zettel_vault_view.dart';

/// Academic Knowledge Workspace — Obsidian-inspired, distraction-free study
/// environment with full-bleed Vault, interactive Knowledge Graph, Study Plans,
/// and Learning Resources.
///
/// Timers, Study Subjects, Study Sessions, Journal, Statistics, and Focus Forest
/// live exclusively in Study Center (zero duplication).
class AcademicScreen extends ConsumerStatefulWidget {
  const AcademicScreen({super.key});

  @override
  ConsumerState<AcademicScreen> createState() => _AcademicScreenState();
}

class _AcademicScreenState extends ConsumerState<AcademicScreen> {
  int _tabIndex = 0;
  String? _selectedNoteId;

  void _openNoteInVault(String? id) {
    setState(() {
      _selectedNoteId = id;
      _tabIndex = 0;
    });
  }

  void _openGraphView() {
    setState(() => _tabIndex = 1);
  }

  @override
  Widget build(BuildContext context) {
    final surfaces = LifeOsSurfaceColors.of(context);
    final notes = ref.watch(academicNotesStreamProvider).value ?? const [];
    final links = ref.watch(academicNoteLinksStreamProvider).value ?? const [];

    return LayoutBuilder(
      builder: (context, constraints) {
        final isCompact = constraints.maxWidth < 700;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Slim, full-bleed workspace header preserving maximum writing height
            Container(
              height: isCompact ? 50 : 46,
              padding: EdgeInsetsDirectional.fromSTEB(
                isCompact ? 12 : 16,
                0,
                isCompact ? 10 : 14,
                0,
              ),
              decoration: BoxDecoration(
                color: surfaces.sidebarBackground.withValues(alpha: 0.78),
                border: Border(
                  bottom: BorderSide(color: surfaces.subtleBorder),
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    LifeOsIcons.academic,
                    size: 16,
                    color: LifeOsTokens.accentAcademic,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Knowledge',
                    style: LifeOsTokens.heading3(
                      color: Theme.of(context).colorScheme.onSurface,
                      size: 14,
                      weight: LifeOsTokens.weightSemibold,
                    ),
                  ),
                  if (!isCompact) ...[
                    const SizedBox(width: 10),
                    Text(
                      '${notes.length} ${notes.length == 1 ? 'note' : 'notes'} · ${links.length} ${links.length == 1 ? 'link' : 'links'}',
                      style: LifeOsTokens.caption(
                        color: surfaces.textMuted,
                        size: 11.2,
                      ),
                    ),
                  ],
                  const SizedBox(width: 14),
                  Expanded(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          _WorkspaceTabPill(
                            icon: LifeOsIcons.fileText,
                            label: 'Vault',
                            selected: _tabIndex == 0,
                            onTap: () => setState(() => _tabIndex = 0),
                          ),
                          const SizedBox(width: 4),
                          _WorkspaceTabPill(
                            icon: LifeOsIcons.version,
                            label: 'Graph',
                            selected: _tabIndex == 1,
                            onTap: () => setState(() => _tabIndex = 1),
                          ),
                          const SizedBox(width: 4),
                          _WorkspaceTabPill(
                            icon: LifeOsIcons.star,
                            label: 'Constellation',
                            selected: _tabIndex == 2,
                            onTap: () => setState(() => _tabIndex = 2),
                          ),
                          const SizedBox(width: 4),
                          _WorkspaceTabPill(
                            icon: LifeOsIcons.resource,
                            label: 'Library',
                            selected: _tabIndex == 3,
                            onTap: () => setState(() => _tabIndex = 3),
                          ),
                          const SizedBox(width: 4),
                          _WorkspaceTabPill(
                            icon: LifeOsIcons.calendar,
                            label: 'Plans',
                            selected: _tabIndex == 4,
                            onTap: () => setState(() => _tabIndex = 4),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (isCompact)
                    LifeOsIconButton(
                      icon: LifeOsIcons.timer,
                      tooltip: 'Focus in Study Center',
                      size: 32,
                      iconSize: 15,
                      color: LifeOsTokens.highlightCyan,
                      onPressed: () =>
                          context.go(AppDestination.studyCenter.path),
                    )
                  else
                    InkWell(
                      onTap: () => context.go(AppDestination.studyCenter.path),
                      borderRadius:
                          LifeOsTokens.borderRadius(LifeOsTokens.radiusSm),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color:
                              LifeOsTokens.highlightCyan.withValues(alpha: 0.1),
                          borderRadius:
                              LifeOsTokens.borderRadius(LifeOsTokens.radiusSm),
                          border: Border.all(
                            color: LifeOsTokens.highlightCyan
                                .withValues(alpha: 0.3),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              LifeOsIcons.timer,
                              size: 13,
                              color: LifeOsTokens.highlightCyan,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'Focus in Study Center',
                              style: LifeOsTokens.caption(
                                color: LifeOsTokens.highlightCyan,
                                size: 11.4,
                                weight: LifeOsTokens.weightMedium,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),

            // Active Workspace Surface
            Expanded(
              child: IndexedStack(
                index: _tabIndex,
                children: [
                  ZettelVaultView(
                    selectedNoteId: _selectedNoteId,
                    onSelectNote: (id) => setState(() => _selectedNoteId = id),
                    onOpenGraphView: _openGraphView,
                  ),
                  ZettelGraphView(onOpenNote: _openNoteInVault),
                  const ConstellationView(),
                  const PersonalLibraryView(),
                  const _PlansTab(),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _WorkspaceTabPill extends StatelessWidget {
  const _WorkspaceTabPill({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final surfaces = LifeOsSurfaceColors.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: LifeOsTokens.borderRadius(LifeOsTokens.radiusSm),
      child: AnimatedContainer(
        duration: LifeOsTokens.animFast,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: selected
              ? LifeOsTokens.primary.withValues(alpha: 0.16)
              : Colors.transparent,
          borderRadius: LifeOsTokens.borderRadius(LifeOsTokens.radiusSm),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 13.5,
              color: selected
                  ? LifeOsTokens.highlightCyan
                  : surfaces.textMuted,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: LifeOsTokens.caption(
                color: selected
                    ? Theme.of(context).colorScheme.onSurface
                    : surfaces.textMuted,
                size: 12,
                weight: selected
                    ? LifeOsTokens.weightMedium
                    : LifeOsTokens.weightRegular,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PlansTab extends ConsumerWidget {
  const _PlansTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plansAsync = ref.watch(studyPlansProvider);
    final subjects = ref.watch(academicSubjectsProvider).value ?? const [];
    final surfaces = LifeOsSurfaceColors.of(context);

    return Align(
      alignment: AlignmentDirectional.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 820),
        child: ListView(
          padding: const EdgeInsetsDirectional.all(LifeOsTokens.spaceLg),
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Study Plans',
                        style: LifeOsTokens.heading1(
                          color: Theme.of(context).colorScheme.onSurface,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Weekly learning targets across your subjects.',
                        style: LifeOsTokens.caption(
                          color: surfaces.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                PrimaryButton(
                  color: LifeOsTokens.accentAcademic,
                  foregroundColor: LifeOsTokens.bgPrimary,
                  onPressed: () => showDialog<void>(
                    context: context,
                    builder: (_) => _AddPlanDialog(subjects: subjects),
                  ),
                  icon: LifeOsIcons.add,
                  child: const Text('New plan'),
                ),
              ],
            ),
            const SizedBox(height: LifeOsTokens.spaceLg),
            plansAsync.when(
              data: (plans) {
                if (plans.isEmpty) {
                  return const Padding(
                    padding: EdgeInsets.symmetric(vertical: 48),
                    child: EmptyState(
                      icon: LifeOsIcons.calendar,
                      iconColor: LifeOsTokens.accentAcademic,
                      title: 'No study plans yet',
                      subtitle:
                          'Set weekly minute targets for your learning goals.',
                    ),
                  );
                }
                return Column(
                  children: [
                    for (int i = 0; i < plans.length; i++) ...[
                      if (i > 0) Divider(height: 1, color: surfaces.subtleBorder),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    plans[i].title,
                                    style:
                                        Theme.of(context).textTheme.titleSmall,
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    '${plans[i].weeklyTargetMinutes} min/week · '
                                    'From ${plans[i].startDate}'
                                    '${plans[i].description.isNotEmpty ? ' — ${plans[i].description}' : ''}',
                                    style: LifeOsTokens.caption(
                                      color: surfaces.textMuted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: LifeOsTokens.accentAcademic
                                    .withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(5),
                              ),
                              child: Text(
                                '${plans[i].weeklyTargetMinutes}m / wk',
                                style: LifeOsTokens.caption(
                                  color: LifeOsTokens.accentAcademic,
                                  size: 11,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                );
              },
              loading: () => const LoadingSkeleton(height: 80),
              error: (e, _) => Text('Unable to load plans: $e'),
            ),
          ],
        ),
      ),
    );
  }
}

class _ResourcesTab extends ConsumerWidget {
  const _ResourcesTab({required this.onOpenNote});

  final ValueChanged<String> onOpenNote;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final resourcesAsync = ref.watch(academicResourcesProvider);
    final subjects = ref.watch(academicSubjectsProvider).value ?? const [];
    final surfaces = LifeOsSurfaceColors.of(context);

    return Align(
      alignment: AlignmentDirectional.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 820),
        child: ListView(
          padding: const EdgeInsetsDirectional.all(LifeOsTokens.spaceLg),
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Learning Resources',
                        style: LifeOsTokens.heading1(
                          color: Theme.of(context).colorScheme.onSurface,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Books, papers, and courses linked directly to Literature notes.',
                        style: LifeOsTokens.caption(
                          color: surfaces.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                PrimaryButton(
                  color: LifeOsTokens.accentAcademic,
                  foregroundColor: LifeOsTokens.bgPrimary,
                  onPressed: () => showDialog<void>(
                    context: context,
                    builder: (_) => _AddResourceDialog(subjects: subjects),
                  ),
                  icon: LifeOsIcons.add,
                  child: const Text('Add resource'),
                ),
              ],
            ),
            const SizedBox(height: LifeOsTokens.spaceLg),
            resourcesAsync.when(
              data: (resources) {
                if (resources.isEmpty) {
                  return const Padding(
                    padding: EdgeInsets.symmetric(vertical: 48),
                    child: EmptyState(
                      icon: LifeOsIcons.resource,
                      iconColor: LifeOsTokens.accentAcademic,
                      title: 'No learning resources',
                      subtitle:
                          'Organize books, papers, courses, and create linked Literature notes.',
                    ),
                  );
                }
                return Column(
                  children: [
                    for (int i = 0; i < resources.length; i++) ...[
                      if (i > 0) Divider(height: 1, color: surfaces.subtleBorder),
                      Builder(
                        builder: (context) {
                          final r = resources[i];
                          return Padding(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            child: Row(
                              children: [
                                const Icon(
                                  LifeOsIcons.resource,
                                  size: 16,
                                  color: LifeOsTokens.accentAcademic,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        r.title,
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleSmall,
                                      ),
                                      Text(
                                        '${r.resourceType.label}'
                                        '${r.reference.isNotEmpty ? ' · ${r.reference}' : ''}',
                                        style: LifeOsTokens.caption(
                                          color: surfaces.textMuted,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                GhostButton(
                                  icon: LifeOsIcons.edit,
                                  color: LifeOsTokens.highlightCyan,
                                  onPressed: () async {
                                    final note = await ref
                                        .read(academicNotesRepositoryProvider)
                                        .createNote(
                                          title: r.title,
                                          noteType: AcademicNoteType.literature,
                                          sourceRef: r.reference.isEmpty
                                              ? r.resourceType.label
                                              : r.reference,
                                          content:
                                              '> [!NOTE] Key Thesis\n> \n\n## Summary\n\n\n## Key Claims\n- \n\n## Connected Ideas\n- ',
                                          tags: [r.resourceType.dbValue],
                                          nowUtc: DateTime.now().toUtc(),
                                        );
                                    onOpenNote(note.id);
                                  },
                                  child: const Text('Note'),
                                ),
                                const SizedBox(width: 6),
                                DropdownButton<ProgressStatus>(
                                  value: r.status,
                                  underline: const SizedBox.shrink(),
                                  items: [
                                    for (final s in ProgressStatus.values)
                                      DropdownMenuItem(
                                        value: s,
                                        child: Text(s.label),
                                      ),
                                  ],
                                  onChanged: (status) {
                                    if (status == null) return;
                                    ref
                                        .read(academicRepositoryProvider)
                                        .updateResourceStatus(
                                          id: r.id,
                                          status: status,
                                          now: ref.read(clockProvider).nowUtc(),
                                        );
                                  },
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ],
                  ],
                );
              },
              loading: () => const LoadingSkeleton(height: 80),
              error: (e, _) => Text('Unable to load resources: $e'),
            ),
          ],
        ),
      ),
    );
  }
}

class _AddPlanDialog extends ConsumerStatefulWidget {
  const _AddPlanDialog({required this.subjects});

  final List<AcademicSubject> subjects;

  @override
  ConsumerState<_AddPlanDialog> createState() => _AddPlanDialogState();
}

class _AddPlanDialogState extends ConsumerState<_AddPlanDialog> {
  final _titleController = TextEditingController();
  final _descController = TextEditingController();
  final _minutesController = TextEditingController(text: '240');

  @override
  void dispose() {
    _titleController.dispose();
    _descController.dispose();
    _minutesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return CustomDialog(
      title: 'New study plan',
      icon: LifeOsIcons.calendar,
      maxWidth: 420,
      actions: [
        SecondaryButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        PrimaryButton(
          color: LifeOsTokens.accentAcademic,
          foregroundColor: LifeOsTokens.bgPrimary,
          onPressed: () async {
            if (_titleController.text.trim().isEmpty) return;
            final now = ref.read(clockProvider).nowUtc();
            await ref.read(academicRepositoryProvider).addPlan(
                  id: ref.read(idGeneratorProvider).nextId(),
                  title: _titleController.text,
                  description: _descController.text,
                  startDate: now.toIso8601String().substring(0, 10),
                  weeklyTargetMinutes:
                      int.tryParse(_minutesController.text.trim()) ?? 180,
                  now: now,
                );
            if (context.mounted) Navigator.of(context).pop();
          },
          child: const Text('Create'),
        ),
      ],
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _titleController,
            autofocus: true,
            decoration: const InputDecoration(labelText: 'Plan title'),
          ),
          const SizedBox(height: LifeOsTokens.spaceMd),
          TextField(
            controller: _descController,
            decoration: const InputDecoration(
              labelText: 'Description (optional)',
            ),
          ),
          const SizedBox(height: LifeOsTokens.spaceMd),
          TextField(
            controller: _minutesController,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Weekly target (minutes)',
            ),
          ),
        ],
      ),
    );
  }
}

class _AddResourceDialog extends ConsumerStatefulWidget {
  const _AddResourceDialog({required this.subjects});

  final List<AcademicSubject> subjects;

  @override
  ConsumerState<_AddResourceDialog> createState() => _AddResourceDialogState();
}

class _AddResourceDialogState extends ConsumerState<_AddResourceDialog> {
  final _titleController = TextEditingController();
  final _refController = TextEditingController();
  ResourceType _type = ResourceType.book;

  @override
  void dispose() {
    _titleController.dispose();
    _refController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return CustomDialog(
      title: 'Add learning resource',
      icon: LifeOsIcons.resource,
      maxWidth: 420,
      actions: [
        SecondaryButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        PrimaryButton(
          color: LifeOsTokens.accentAcademic,
          foregroundColor: LifeOsTokens.bgPrimary,
          onPressed: () async {
            if (_titleController.text.trim().isEmpty) return;
            await ref.read(academicRepositoryProvider).addResource(
                  id: ref.read(idGeneratorProvider).nextId(),
                  title: _titleController.text,
                  resourceType: _type,
                  reference: _refController.text,
                  now: ref.read(clockProvider).nowUtc(),
                );
            if (context.mounted) Navigator.of(context).pop();
          },
          child: const Text('Add'),
        ),
      ],
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _titleController,
            autofocus: true,
            decoration: const InputDecoration(labelText: 'Title'),
          ),
          const SizedBox(height: LifeOsTokens.spaceMd),
          DropdownButtonFormField<ResourceType>(
            initialValue: _type,
            decoration: const InputDecoration(labelText: 'Type'),
            items: [
              for (final t in ResourceType.values)
                DropdownMenuItem(value: t, child: Text(t.label)),
            ],
            onChanged: (v) {
              if (v != null) setState(() => _type = v);
            },
          ),
          const SizedBox(height: LifeOsTokens.spaceMd),
          TextField(
            controller: _refController,
            decoration: const InputDecoration(
              labelText: 'Reference / author / URL (optional)',
            ),
          ),
        ],
      ),
    );
  }
}
