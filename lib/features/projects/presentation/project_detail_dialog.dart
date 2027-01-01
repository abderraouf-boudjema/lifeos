import 'package:drift/drift.dart' hide Column;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/database_provider.dart';
import '../../../core/services/core_providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/id_generator.dart';
import '../../../core/widgets/lifeos_widgets.dart';
import '../../tasks/data/tasks_providers.dart';
import '../../tasks/domain/task_item.dart';
import '../domain/project_item.dart';

Future<void> showProjectDetailDialog(
  BuildContext context, {
  required ProjectItem project,
}) {
  return showDialog<void>(
    context: context,
    builder: (_) => _ProjectDetailDialog(project: project),
  );
}

class _ProjectDetailDialog extends ConsumerStatefulWidget {
  const _ProjectDetailDialog({required this.project});

  final ProjectItem project;

  @override
  ConsumerState<_ProjectDetailDialog> createState() =>
      _ProjectDetailDialogState();
}

class _ProjectDetailDialogState extends ConsumerState<_ProjectDetailDialog> {
  final _milestoneCtrl = TextEditingController();

  @override
  void dispose() {
    _milestoneCtrl.dispose();
    super.dispose();
  }

  Future<void> _addMilestone() async {
    final title = _milestoneCtrl.text.trim();
    if (title.isEmpty) return;
    final db = ref.read(appDatabaseProvider);
    final now = ref.read(clockProvider).nowUtc();
    await db.into(db.projectMilestones).insert(
          ProjectMilestonesCompanion.insert(
            id: const UuidV4Generator().nextId(),
            projectId: widget.project.id,
            title: title,
            createdAt: now,
            updatedAt: now,
          ),
        );
    _milestoneCtrl.clear();
  }

  Future<void> _toggleMilestone(ProjectMilestoneRow m) async {
    final db = ref.read(appDatabaseProvider);
    final now = ref.read(clockProvider).nowUtc();
    await (db.update(db.projectMilestones)..where((t) => t.id.equals(m.id)))
        .write(
      ProjectMilestonesCompanion(
        isCompleted: Value(!m.isCompleted),
        completedAt: Value(!m.isCompleted ? now : null),
        updatedAt: Value(now),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final db = ref.watch(appDatabaseProvider);
    final surfaces = LifeOsSurfaceColors.of(context);
    final tasks = (ref.watch(tasksStreamProvider).value ?? const [])
        .where((t) => t.projectId == widget.project.id)
        .toList();
    final completedTasks =
        tasks.where((t) => t.status == TaskStatus.completed).length;

    return AlertDialog(
      title: Row(
        children: [
          const Icon(
            LifeOsIcons.projects,
            size: 18,
            color: LifeOsTokens.warning,
          ),
          const SizedBox(width: 8),
          Expanded(child: Text(widget.project.name)),
        ],
      ),
      content: SizedBox(
        width: 560,
        height: 440,
        child: StreamBuilder<List<ProjectMilestoneRow>>(
          stream: (db.select(db.projectMilestones)
                ..where((t) =>
                    t.projectId.equals(widget.project.id) &
                    t.deletedAt.isNull()))
              .watch(),
          builder: (context, snapshot) {
            final milestones = snapshot.data ?? const [];
            final doneMilestones =
                milestones.where((m) => m.isCompleted).length;
            final totalItems = tasks.length + milestones.length;
            final doneItems = completedTasks + doneMilestones;
            final progress = totalItems > 0 ? doneItems / totalItems : 0.0;

            return ListView(
              children: [
                if (widget.project.description.isNotEmpty) ...[
                  Text(
                    widget.project.description,
                    style: LifeOsTokens.bodySmall(
                      color: surfaces.textMuted,
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
                LinearProgressIndicator(value: progress),
                const SizedBox(height: 6),
                Text(
                  'Progress: ${(progress * 100).round()}% · '
                  '$doneMilestones/${milestones.length} milestones · '
                  '$completedTasks/${tasks.length} tasks',
                  style: LifeOsTokens.caption(color: surfaces.textMuted),
                ),
                const SizedBox(height: 14),
                Text(
                  'Milestones',
                  style: LifeOsTokens.heading3(
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _milestoneCtrl,
                        decoration: const InputDecoration(
                          hintText: 'Add milestone...',
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    SecondaryButton(
                      onPressed: _addMilestone,
                      icon: LifeOsIcons.add,
                      child: const Text('Add'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                for (final m in milestones)
                  CheckboxListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    value: m.isCompleted,
                    onChanged: (_) => _toggleMilestone(m),
                    title: Text(m.title),
                    subtitle: m.dueDate != null
                        ? Text(DateFormat.yMMMd().format(m.dueDate!.toLocal()))
                        : null,
                  ),
                if (tasks.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(
                    'Linked Tasks',
                    style: LifeOsTokens.heading3(
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: 6),
                  for (final t in tasks)
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(
                        t.status == TaskStatus.completed
                            ? LifeOsIcons.completed
                            : LifeOsIcons.pending,
                        size: 16,
                      ),
                      title: Text(t.title),
                      trailing: Text(t.priority.label),
                    ),
                ],
              ],
            );
          },
        ),
      ),
      actions: [
        GhostButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Close'),
        ),
      ],
    );
  }
}
