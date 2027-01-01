import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/core_providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/date_key.dart';
import '../../../core/widgets/lifeos_widgets.dart';
import '../../goals/data/goals_providers.dart';
import '../../goals/domain/entities/strategic_goal.dart';
import '../../tasks/data/tasks_providers.dart';
import '../data/projects_repository.dart';
import '../domain/project_item.dart';
import 'project_detail_dialog.dart';

class ProjectsScreen extends ConsumerWidget {
  const ProjectsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final surfaces = LifeOsSurfaceColors.of(context);
    final projectsAsync = ref.watch(projectsStreamProvider);
    final goals = ref.watch(goalsStreamProvider).value ?? const [];
    final tasks = ref.watch(tasksStreamProvider).value ?? const [];
    final goalById = <String, StrategicGoal>{for (final g in goals) g.id: g};

    return Align(
      alignment: AlignmentDirectional.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          maxWidth: LifeOsTokens.maxContentWidth,
        ),
        child: ListView(
          padding: const EdgeInsetsDirectional.fromSTEB(
            LifeOsTokens.spaceLg,
            LifeOsTokens.spaceLg,
            LifeOsTokens.spaceLg,
            LifeOsTokens.spaceXl,
          ),
          children: [
            ModuleHeroBanner(
              assetPath: 'assets/images/projects_banner.jpg',
              overline: 'Modules · Execution',
              title: 'Projects',
              subtitle:
                  'Focused initiatives connected to your strategic goals.',
              accentColor: surfaces.accentPrimary,
              actions: PrimaryButton(
                onPressed: () => _showProjectDialog(context, goals: goals),
                icon: LifeOsIcons.add,
                child: const Text('New project'),
              ),
            ),
            const SizedBox(height: LifeOsTokens.spaceLg),
            projectsAsync.when(
              data: (projects) {
                if (projects.isEmpty) {
                  return ElevatedCard(
                    padding:
                        const EdgeInsetsDirectional.all(LifeOsTokens.spaceXl),
                    child: EmptyState(
                      icon: LifeOsIcons.projects,
                      title: 'No active projects',
                      subtitle:
                          'Group related tasks under a project and connect it to a strategic goal.',
                      actionLabel: 'Create project',
                      onAction: () => _showProjectDialog(context, goals: goals),
                    ),
                  );
                }

                return LayoutBuilder(
                  builder: (context, constraints) {
                    final wide = constraints.maxWidth >= 760;
                    const gap = LifeOsTokens.spaceMd;
                    final w = wide ? (constraints.maxWidth - gap) / 2 : null;

                    final cards = [
                      for (final project in projects)
                        _ProjectCard(
                          project: project,
                          goalTitle: project.goalId == null
                              ? null
                              : goalById[project.goalId!]?.title,
                          linkedTaskCount: tasks
                              .where((t) => t.projectId == project.id)
                              .length,
                          onEdit: () => _showProjectDialog(
                            context,
                            goals: goals,
                            existing: project,
                          ),
                          onDelete: () => ref
                              .read(projectsRepositoryProvider)
                              .softDeleteProject(
                                id: project.id,
                                now: ref.read(clockProvider).nowUtc(),
                              ),
                        ),
                    ];

                    if (wide) {
                      return Wrap(
                        spacing: gap,
                        runSpacing: gap,
                        children: [
                          for (final c in cards) SizedBox(width: w, child: c),
                        ],
                      );
                    }
                    return Column(
                      children: [
                        for (int i = 0; i < cards.length; i++) ...[
                          if (i > 0) const SizedBox(height: gap),
                          cards[i],
                        ],
                      ],
                    );
                  },
                );
              },
              loading: () => const Column(
                children: [
                  LoadingSkeleton(height: 110),
                  SizedBox(height: LifeOsTokens.spaceMd),
                  LoadingSkeleton(height: 110),
                ],
              ),
              error: (e, _) => Text('Unable to load projects: $e'),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProjectCard extends StatelessWidget {
  const _ProjectCard({
    required this.project,
    required this.linkedTaskCount,
    required this.onEdit,
    required this.onDelete,
    this.goalTitle,
  });

  final ProjectItem project;
  final String? goalTitle;
  final int linkedTaskCount;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final surfaces = LifeOsSurfaceColors.of(context);
    final statusColor = switch (project.status) {
      ProjectStatus.active => surfaces.accentPrimary,
      ProjectStatus.completed => surfaces.success,
      ProjectStatus.onHold => surfaces.warning,
      ProjectStatus.archived => surfaces.textMuted,
    };

    return ElevatedCard(
      onTap: () => showProjectDetailDialog(context, project: project),
      padding: const EdgeInsetsDirectional.all(LifeOsTokens.cardContentPadding),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.12),
                  borderRadius:
                      LifeOsTokens.borderRadius(LifeOsTokens.radiusSm),
                ),
                child: Icon(
                  LifeOsIcons.projects,
                  size: 16,
                  color: statusColor,
                ),
              ),
              const SizedBox(width: LifeOsTokens.spaceMdSm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(project.name, style: theme.textTheme.titleMedium),
                    Text(
                      project.status.label,
                      style: LifeOsTokens.caption(
                        color: statusColor,
                        size: 11,
                        weight: LifeOsTokens.weightSemibold,
                      ),
                    ),
                  ],
                ),
              ),
              PopupMenuButton<String>(
                tooltip: 'Project actions',
                icon: Icon(
                  LifeOsIcons.more,
                  size: 16,
                  color: surfaces.textMuted,
                ),
                onSelected: (action) {
                  if (action == 'edit') {
                    onEdit();
                  } else if (action == 'delete') {
                    onDelete();
                  }
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'edit', child: Text('Edit')),
                  PopupMenuItem(value: 'delete', child: Text('Delete')),
                ],
              ),
            ],
          ),
          if (project.description.isNotEmpty) ...[
            const SizedBox(height: LifeOsTokens.spaceSm),
            Text(
              project.description,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall,
            ),
          ],
          const SizedBox(height: LifeOsTokens.spaceMd),
          Wrap(
            spacing: LifeOsTokens.spaceSm,
            runSpacing: 6,
            children: [
              Text(
                '$linkedTaskCount ${linkedTaskCount == 1 ? 'task' : 'tasks'}',
                style: LifeOsTokens.caption(color: surfaces.textMuted),
              ),
              if (goalTitle != null)
                Text(
                  '· $goalTitle',
                  style: LifeOsTokens.caption(color: surfaces.accentSecondary),
                ),
              if (project.targetDate != null)
                Text(
                  '· Target ${formatDateKey(project.targetDate!.toLocal())}',
                  style: LifeOsTokens.caption(color: surfaces.textMuted),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

Future<void> _showProjectDialog(
  BuildContext context, {
  required List<StrategicGoal> goals,
  ProjectItem? existing,
}) {
  return showDialog<void>(
    context: context,
    builder: (_) => _ProjectDialog(goals: goals, existing: existing),
  );
}

class _ProjectDialog extends ConsumerStatefulWidget {
  const _ProjectDialog({required this.goals, this.existing});

  final List<StrategicGoal> goals;
  final ProjectItem? existing;

  @override
  ConsumerState<_ProjectDialog> createState() => _ProjectDialogState();
}

class _ProjectDialogState extends ConsumerState<_ProjectDialog> {
  late final TextEditingController _nameController;
  late final TextEditingController _descController;
  late ProjectStatus _status;
  late String? _goalId;
  late DateTime? _targetDate;
  String? _error;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _nameController = TextEditingController(text: e?.name ?? '');
    _descController = TextEditingController(text: e?.description ?? '');
    _status = e?.status ?? ProjectStatus.active;
    _goalId = e?.goalId;
    _targetDate = e?.targetDate?.toLocal();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final existing = widget.existing;
    final surfaces = LifeOsSurfaceColors.of(context);

    return CustomDialog(
      title: existing == null ? 'New project' : 'Edit project',
      subtitle: 'Connect initiatives directly to locked strategic goals.',
      icon: LifeOsIcons.projects,
      maxWidth: 460,
      actions: [
        SecondaryButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        PrimaryButton(
          icon: existing == null ? LifeOsIcons.add : LifeOsIcons.save,
          onPressed: () async {
            final name = _nameController.text.trim();
            if (name.isEmpty) {
              setState(() => _error = 'Name is required.');
              return;
            }
            final repo = ref.read(projectsRepositoryProvider);
            final now = ref.read(clockProvider).nowUtc();
            if (existing == null) {
              await repo.createProject(
                id: ref.read(idGeneratorProvider).nextId(),
                name: name,
                description: _descController.text,
                goalId: _goalId,
                status: _status,
                targetDate: _targetDate,
                now: now,
              );
            } else {
              await repo.updateProject(
                id: existing.id,
                name: name,
                description: _descController.text,
                goalId: _goalId,
                lifeAreaId: existing.lifeAreaId,
                status: _status,
                targetDate: _targetDate,
                clearTargetDate: _targetDate == null,
                now: now,
              );
            }
            if (context.mounted) Navigator.of(context).pop();
          },
          child: Text(existing == null ? 'Create' : 'Save'),
        ),
      ],
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _nameController,
            autofocus: true,
            decoration: const InputDecoration(labelText: 'Project name'),
          ),
          const SizedBox(height: LifeOsTokens.spaceMd),
          TextField(
            controller: _descController,
            maxLines: 2,
            decoration: const InputDecoration(
              labelText: 'Description (optional)',
            ),
          ),
          const SizedBox(height: LifeOsTokens.spaceMd),
          DropdownButtonFormField<ProjectStatus>(
            initialValue: _status,
            decoration: const InputDecoration(labelText: 'Status'),
            items: [
              for (final s in ProjectStatus.values)
                DropdownMenuItem(value: s, child: Text(s.label)),
            ],
            onChanged: (value) {
              if (value != null) setState(() => _status = value);
            },
          ),
          const SizedBox(height: LifeOsTokens.spaceMd),
          DropdownButtonFormField<String?>(
            initialValue: _goalId,
            decoration: const InputDecoration(
              labelText: 'Linked strategic goal (optional)',
            ),
            items: [
              const DropdownMenuItem<String?>(
                value: null,
                child: Text('None'),
              ),
              for (final goal in widget.goals)
                DropdownMenuItem<String?>(
                  value: goal.id,
                  child: Text(goal.title, overflow: TextOverflow.ellipsis),
                ),
            ],
            onChanged: (value) => setState(() => _goalId = value),
          ),
          const SizedBox(height: LifeOsTokens.spaceMdSm),
          Row(
            children: [
              Expanded(
                child: Text(
                  _targetDate == null
                      ? 'Target date: not set'
                      : 'Target date: ${formatDateKey(_targetDate!)}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
              GhostButton(
                color: surfaces.accentPrimary,
                onPressed: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: _targetDate ?? DateTime.now(),
                    firstDate: DateTime(2020),
                    lastDate: DateTime(2100),
                  );
                  if (picked != null && mounted) {
                    setState(() => _targetDate = dateOnly(picked));
                  }
                },
                child: const Text('Pick date'),
              ),
            ],
          ),
          if (_error != null) ...[
            const SizedBox(height: LifeOsTokens.spaceSm),
            Text(_error!, style: LifeOsTokens.bodySmall(color: surfaces.error)),
          ],
        ],
      ),
    );
  }
}
