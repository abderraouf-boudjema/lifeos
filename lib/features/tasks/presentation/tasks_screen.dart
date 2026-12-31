import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/core_providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/date_key.dart';
import '../../../core/widgets/lifeos_widgets.dart';
import '../../goals/data/goals_providers.dart';
import '../../goals/domain/entities/strategic_goal.dart';
import '../data/tasks_providers.dart';
import '../domain/task_item.dart';

enum _TaskFilter { open, today, upcoming, completed }

class TasksScreen extends ConsumerStatefulWidget {
  const TasksScreen({super.key});

  @override
  ConsumerState<TasksScreen> createState() => _TasksScreenState();
}

class _TasksScreenState extends ConsumerState<TasksScreen> {
  _TaskFilter _filter = _TaskFilter.open;
  String _sortBy = 'due'; // 'due' or 'priority'

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final surfaces = LifeOsSurfaceColors.of(context);
    final tasksAsync = ref.watch(tasksStreamProvider);
    final goals = ref.watch(goalsStreamProvider).value ?? const [];
    final goalById = <String, StrategicGoal>{for (final g in goals) g.id: g};
    final today = dateOnly(ref.watch(clockProvider).nowUtc().toLocal());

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
              assetPath: 'assets/images/tasks_banner.jpg',
              overline: 'Daily Operations',
              title: 'Tasks',
              subtitle:
                  'Flexible everyday actions — editable and adjustable anytime.',
              accentColor: surfaces.accentPrimary,
              actions: PrimaryButton(
                onPressed: () =>
                    showCreateOrEditTaskDialog(context, goals: goals),
                icon: LifeOsIcons.add,
                child: const Text('New task'),
              ),
            ),
            const SizedBox(height: LifeOsTokens.spaceLg),
            // Filters + Sort
            Wrap(
              spacing: LifeOsTokens.spaceSm,
              runSpacing: LifeOsTokens.spaceSm,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Wrap(
                  spacing: LifeOsTokens.spaceSm,
                  runSpacing: LifeOsTokens.spaceSm,
                  children: [
                    LifeOsFilterChip(
                      label: 'Open',
                      selected: _filter == _TaskFilter.open,
                      onSelected: (_) =>
                          setState(() => _filter = _TaskFilter.open),
                    ),
                    LifeOsFilterChip(
                      label: 'Today',
                      selected: _filter == _TaskFilter.today,
                      onSelected: (_) =>
                          setState(() => _filter = _TaskFilter.today),
                    ),
                    LifeOsFilterChip(
                      label: 'Upcoming',
                      selected: _filter == _TaskFilter.upcoming,
                      onSelected: (_) =>
                          setState(() => _filter = _TaskFilter.upcoming),
                    ),
                    LifeOsFilterChip(
                      label: 'Completed',
                      selected: _filter == _TaskFilter.completed,
                      onSelected: (_) =>
                          setState(() => _filter = _TaskFilter.completed),
                    ),
                  ],
                ),
                PopupMenuButton<String>(
                  tooltip: 'Sort tasks',
                  onSelected: (value) => setState(() => _sortBy = value),
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'due', child: Text('Sort by due date')),
                    PopupMenuItem(
                      value: 'priority',
                      child: Text('Sort by priority'),
                    ),
                  ],
                  child: Container(
                    padding: const EdgeInsetsDirectional.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: surfaces.cardElevated.withValues(alpha: 0.7),
                      borderRadius:
                          LifeOsTokens.borderRadius(LifeOsTokens.radiusFull),
                      border: Border.all(
                        color: surfaces.subtleBorder,
                        width: 1,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          LifeOsIcons.sliders,
                          size: 13,
                          color: surfaces.textMuted,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          _sortBy == 'priority' ? 'Priority' : 'Due date',
                          style: LifeOsTokens.label(
                            color: theme.colorScheme.onSurfaceVariant,
                            size: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: LifeOsTokens.spaceMd),
            tasksAsync.when(
              data: (tasks) {
                final filtered = tasks
                    .where((t) {
                      final dueLocal = t.dueAt?.toLocal();
                      return switch (_filter) {
                        _TaskFilter.open => t.status.isOpen,
                        _TaskFilter.completed =>
                          t.status == TaskStatus.completed,
                        _TaskFilter.today =>
                          t.status.isOpen &&
                              dueLocal != null &&
                              !dateOnly(dueLocal).isAfter(today),
                        _TaskFilter.upcoming =>
                          t.status.isOpen &&
                              dueLocal != null &&
                              dateOnly(dueLocal).isAfter(today),
                      };
                    })
                    .toList();

                if (_sortBy == 'priority') {
                  int rank(TaskPriority p) => switch (p) {
                        TaskPriority.urgent => 0,
                        TaskPriority.high => 1,
                        TaskPriority.medium => 2,
                        TaskPriority.low => 3,
                      };
                  filtered.sort(
                    (a, b) => rank(a.priority).compareTo(rank(b.priority)),
                  );
                } else {
                  filtered.sort((a, b) {
                    final da = a.dueAt ?? DateTime(2100);
                    final db = b.dueAt ?? DateTime(2100);
                    return da.compareTo(db);
                  });
                }

                if (filtered.isEmpty) {
                  return ElevatedCard(
                    padding:
                        const EdgeInsetsDirectional.all(LifeOsTokens.spaceXl),
                    child: EmptyState(
                      icon: LifeOsIcons.tasks,
                      title: tasks.isEmpty
                          ? 'Clear workspace'
                          : 'No matching tasks',
                      subtitle: tasks.isEmpty
                          ? 'Add everyday operational actions and optionally link them to locked strategic goals.'
                          : 'Try switching the filter to see other tasks.',
                      actionLabel: tasks.isEmpty ? 'Add first task' : null,
                      onAction: tasks.isEmpty
                          ? () => showCreateOrEditTaskDialog(
                                context,
                                goals: goals,
                              )
                          : null,
                    ),
                  );
                }

                return Column(
                  children: [
                    for (int i = 0; i < filtered.length; i++) ...[
                      if (i > 0) const SizedBox(height: LifeOsTokens.spaceSm),
                      _TaskCardRow(
                        task: filtered[i],
                        goalTitle: filtered[i].goalId == null
                            ? null
                            : goalById[filtered[i].goalId!]?.title,
                        goals: goals,
                      ),
                    ],
                  ],
                );
              },
              loading: () => const Column(
                children: [
                  LoadingSkeleton(height: 64),
                  SizedBox(height: LifeOsTokens.spaceSm),
                  LoadingSkeleton(height: 64),
                ],
              ),
              error: (e, _) => Text('Unable to load tasks: $e'),
            ),
          ],
        ),
      ),
    );
  }
}

class _TaskCardRow extends ConsumerWidget {
  const _TaskCardRow({
    required this.task,
    required this.goals,
    this.goalTitle,
  });

  final TaskItem task;
  final String? goalTitle;
  final List<StrategicGoal> goals;

  Color _priorityColor(LifeOsSurfaceColors surfaces, TaskPriority p) {
    return switch (p) {
      TaskPriority.urgent || TaskPriority.high => surfaces.error,
      TaskPriority.medium => surfaces.warning,
      TaskPriority.low => surfaces.success,
    };
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final surfaces = LifeOsSurfaceColors.of(context);
    final isDone = task.status == TaskStatus.completed;
    final dueLocal = task.dueAt?.toLocal();
    final pColor = _priorityColor(surfaces, task.priority);

    return ElevatedCard(
      borderRadius: LifeOsTokens.borderRadius(LifeOsTokens.radiusMd),
      borderColor: isDone
          ? surfaces.success.withValues(alpha: 0.28)
          : surfaces.subtleBorder,
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: LifeOsTokens.spaceMdSm,
        vertical: LifeOsTokens.spaceSm + 2,
      ),
      child: Row(
        children: [
          Checkbox(
            value: isDone,
            activeColor: surfaces.success,
            onChanged: (value) async {
              await ref.read(tasksRepositoryProvider).toggleCompleted(
                    task: task,
                    completed: value ?? false,
                    nextRecurringId: ref.read(idGeneratorProvider).nextId(),
                    now: ref.read(clockProvider).nowUtc(),
                  );
            },
          ),
          const SizedBox(width: LifeOsTokens.spaceXs),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AnimatedDefaultTextStyle(
                  duration: LifeOsTokens.animFast,
                  style: theme.textTheme.bodyLarge!.copyWith(
                    fontWeight: LifeOsTokens.weightMedium,
                    color: isDone
                        ? surfaces.textMuted
                        : theme.colorScheme.onSurface,
                    decoration: isDone ? TextDecoration.lineThrough : null,
                  ),
                  child: Text(task.title),
                ),
                const SizedBox(height: 4),
                Wrap(
                  spacing: LifeOsTokens.spaceSm,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsetsDirectional.symmetric(
                        horizontal: 7,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: pColor.withValues(alpha: 0.14),
                        borderRadius:
                            LifeOsTokens.borderRadius(LifeOsTokens.radiusXs),
                      ),
                      child: Text(
                        task.priority.label,
                        style: LifeOsTokens.caption(
                          color: pColor,
                          size: 10.5,
                          weight: LifeOsTokens.weightSemibold,
                        ),
                      ),
                    ),
                    if (dueLocal != null)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            LifeOsIcons.pending,
                            size: 11,
                            color: surfaces.textMuted,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            formatDateKey(dueLocal),
                            style: LifeOsTokens.caption(
                              color: surfaces.textMuted,
                              size: 11,
                            ),
                          ),
                        ],
                      ),
                    if (goalTitle != null)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            LifeOsIcons.goals,
                            size: 11,
                            color: surfaces.accentPrimary,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            goalTitle!,
                            style: LifeOsTokens.caption(
                              color: surfaces.accentPrimary,
                              size: 11,
                            ),
                          ),
                        ],
                      ),
                    if (task.recurrence != RecurrenceRule.none)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            LifeOsIcons.habits,
                            size: 11,
                            color: surfaces.textMuted,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            task.recurrence.label,
                            style: LifeOsTokens.caption(
                              color: surfaces.textMuted,
                              size: 11,
                            ),
                          ),
                        ],
                      ),
                    if (task.postponedCount > 0)
                      Text(
                        'Postponed ${task.postponedCount}×',
                        style: LifeOsTokens.caption(
                          color: surfaces.warning,
                          size: 11,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          PopupMenuButton<String>(
            tooltip: 'Task actions',
            icon: Icon(
              LifeOsIcons.more,
              size: 16,
              color: surfaces.textMuted,
            ),
            onSelected: (action) async {
              final repo = ref.read(tasksRepositoryProvider);
              final now = ref.read(clockProvider).nowUtc();
              switch (action) {
                case 'edit':
                  await showCreateOrEditTaskDialog(
                    context,
                    goals: goals,
                    existing: task,
                  );
                case 'postpone':
                  final base = task.dueAt?.toLocal() ?? now.toLocal();
                  await repo.postponeTask(
                    task: task,
                    newDueAt: dateOnly(base).add(const Duration(days: 1)),
                    now: now,
                  );
                case 'delete':
                  await repo.softDeleteTask(id: task.id, now: now);
              }
            },
            itemBuilder: (_) => [
              const PopupMenuItem(value: 'edit', child: Text('Edit')),
              if (task.status.isOpen)
                const PopupMenuItem(
                  value: 'postpone',
                  child: Text('Postpone +1 day'),
                ),
              const PopupMenuItem(value: 'delete', child: Text('Delete')),
            ],
          ),
        ],
      ),
    );
  }
}

Future<void> showCreateOrEditTaskDialog(
  BuildContext context, {
  required List<StrategicGoal> goals,
  TaskItem? existing,
  DateTime? initialDueDate,
}) {
  return showDialog<void>(
    context: context,
    builder: (_) => _TaskDialog(
      goals: goals,
      existing: existing,
      initialDueDate: initialDueDate,
    ),
  );
}

class _TaskDialog extends ConsumerStatefulWidget {
  const _TaskDialog({required this.goals, this.existing, this.initialDueDate});

  final List<StrategicGoal> goals;
  final TaskItem? existing;
  final DateTime? initialDueDate;

  @override
  ConsumerState<_TaskDialog> createState() => _TaskDialogState();
}

class _TaskDialogState extends ConsumerState<_TaskDialog> {
  late final TextEditingController _titleController;
  late final TextEditingController _notesController;
  late TaskPriority _priority;
  late RecurrenceRule _recurrence;
  late String? _goalId;
  late DateTime? _dueDate;
  String? _error;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _titleController = TextEditingController(text: e?.title ?? '');
    _notesController = TextEditingController(text: e?.notes ?? '');
    _priority = e?.priority ?? TaskPriority.medium;
    _recurrence = e?.recurrence ?? RecurrenceRule.none;
    _goalId = e?.goalId;
    _dueDate = e?.dueAt?.toLocal() ?? widget.initialDueDate;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final existing = widget.existing;
    final surfaces = LifeOsSurfaceColors.of(context);

    return CustomDialog(
      title: existing == null ? 'New task' : 'Edit task',
      subtitle: 'Operational tasks can be adjusted or postponed anytime.',
      icon: LifeOsIcons.tasks,
      maxWidth: 480,
      actions: [
        SecondaryButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        PrimaryButton(
          icon: existing == null ? LifeOsIcons.add : LifeOsIcons.save,
          onPressed: () async {
            final title = _titleController.text.trim();
            if (title.isEmpty) {
              setState(() => _error = 'Title is required.');
              return;
            }
            final repo = ref.read(tasksRepositoryProvider);
            final now = ref.read(clockProvider).nowUtc();
            if (existing == null) {
              await repo.createTask(
                id: ref.read(idGeneratorProvider).nextId(),
                title: title,
                notes: _notesController.text,
                goalId: _goalId,
                priority: _priority,
                dueAt: _dueDate,
                recurrence: _recurrence,
                now: now,
              );
            } else {
              await repo.updateTask(
                id: existing.id,
                title: title,
                notes: _notesController.text,
                goalId: _goalId,
                projectId: existing.projectId,
                priority: _priority,
                status: existing.status,
                dueAt: _dueDate,
                clearDueAt: _dueDate == null,
                recurrence: _recurrence,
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
            controller: _titleController,
            autofocus: true,
            decoration: const InputDecoration(labelText: 'Title'),
          ),
          const SizedBox(height: LifeOsTokens.spaceMd),
          TextField(
            controller: _notesController,
            maxLines: 2,
            decoration: const InputDecoration(labelText: 'Notes (optional)'),
          ),
          const SizedBox(height: LifeOsTokens.spaceMd),
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<TaskPriority>(
                  initialValue: _priority,
                  decoration: const InputDecoration(labelText: 'Priority'),
                  items: [
                    for (final p in TaskPriority.values)
                      DropdownMenuItem(value: p, child: Text(p.label)),
                  ],
                  onChanged: (value) {
                    if (value != null) setState(() => _priority = value);
                  },
                ),
              ),
              const SizedBox(width: LifeOsTokens.spaceSm),
              Expanded(
                child: DropdownButtonFormField<RecurrenceRule>(
                  initialValue: _recurrence,
                  decoration: const InputDecoration(labelText: 'Repeat'),
                  items: [
                    for (final r in RecurrenceRule.values)
                      DropdownMenuItem(value: r, child: Text(r.label)),
                  ],
                  onChanged: (value) {
                    if (value != null) setState(() => _recurrence = value);
                  },
                ),
              ),
            ],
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
              Icon(LifeOsIcons.calendar, size: 15, color: surfaces.textMuted),
              const SizedBox(width: LifeOsTokens.spaceSm),
              Expanded(
                child: Text(
                  _dueDate == null
                      ? 'Due date: none'
                      : 'Due date: ${formatDateKey(_dueDate!)}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
              GhostButton(
                color: surfaces.accentPrimary,
                onPressed: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: _dueDate ?? DateTime.now(),
                    firstDate: DateTime(2020),
                    lastDate: DateTime(2100),
                  );
                  if (picked != null && mounted) {
                    setState(() => _dueDate = dateOnly(picked));
                  }
                },
                child: const Text('Pick date'),
              ),
              if (_dueDate != null)
                LifeOsIconButton(
                  icon: LifeOsIcons.close,
                  tooltip: 'Clear date',
                  size: 30,
                  iconSize: 14,
                  showBorder: false,
                  backgroundColor: Colors.transparent,
                  onPressed: () => setState(() => _dueDate = null),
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
