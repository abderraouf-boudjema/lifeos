import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/services/core_providers.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/lifeos_widgets.dart';
import '../../../tasks/data/tasks_providers.dart';
import '../../../tasks/domain/task_item.dart';

/// Opens a focused quick-add task dialog backed by the real Drift repository.
Future<void> showQuickTaskDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (context) => const _QuickTaskDialog(),
  );
}

class _QuickTaskDialog extends ConsumerStatefulWidget {
  const _QuickTaskDialog();

  @override
  ConsumerState<_QuickTaskDialog> createState() => _QuickTaskDialogState();
}

class _QuickTaskDialogState extends ConsumerState<_QuickTaskDialog> {
  final _titleController = TextEditingController();
  TaskPriority _priority = TaskPriority.medium;
  bool _dueToday = true;
  bool _saving = false;

  @override
  void dispose() {
    _titleController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final title = _titleController.text.trim();
    if (title.isEmpty || _saving) return;
    setState(() => _saving = true);

    final now = ref.read(clockProvider).nowUtc();
    final localNow = now.toLocal();
    final dueAt = _dueToday
        ? DateTime(localNow.year, localNow.month, localNow.day, 18)
        : null;

    await ref.read(tasksRepositoryProvider).createTask(
          id: ref.read(idGeneratorProvider).nextId(),
          title: title,
          priority: _priority,
          dueAt: dueAt,
          now: now,
        );

    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final surfaces = LifeOsSurfaceColors.of(context);

    return CustomDialog(
      title: 'Quick add task',
      subtitle: 'Operational tasks remain flexible and editable anytime.',
      icon: LifeOsIcons.tasks,
      maxWidth: 460,
      actions: [
        SecondaryButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        PrimaryButton(
          isLoading: _saving,
          icon: LifeOsIcons.add,
          onPressed: _save,
          child: const Text('Add task'),
        ),
      ],
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _titleController,
            autofocus: true,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _save(),
            decoration: const InputDecoration(
              labelText: 'Task title',
              hintText: 'e.g. Solve 5 mechanics problems',
            ),
          ),
          const SizedBox(height: LifeOsTokens.spaceMd),
          Text(
            'PRIORITY',
            style: LifeOsTokens.sectionOverline(color: surfaces.textMuted),
          ),
          const SizedBox(height: LifeOsTokens.spaceSm),
          Wrap(
            spacing: LifeOsTokens.spaceSm,
            runSpacing: LifeOsTokens.spaceSm,
            children: [
              for (final priority in TaskPriority.values)
                LifeOsFilterChip(
                  label: priority.label,
                  selected: _priority == priority,
                  onSelected: (_) => setState(() => _priority = priority),
                ),
            ],
          ),
          const SizedBox(height: LifeOsTokens.spaceMd),
          SwitchListTile(
            contentPadding: EdgeInsetsDirectional.zero,
            title: const Text('Due today'),
            subtitle: Text(
              'Appears in today\'s agenda timeline',
              style: LifeOsTokens.caption(color: surfaces.textMuted),
            ),
            value: _dueToday,
            onChanged: (value) => setState(() => _dueToday = value),
          ),
        ],
      ),
    );
  }
}
