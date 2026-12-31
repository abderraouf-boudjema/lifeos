import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/core_providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/lifeos_widgets.dart';
import '../../../l10n/app_localizations.dart';
import '../data/goals_providers.dart';
import '../domain/entities/goal_enums.dart';
import '../domain/entities/life_area.dart';
import '../domain/entities/strategic_goal.dart';
import '../domain/exceptions/goal_locking_exception.dart';

String formatShortDate(DateTime date) {
  final d = date.toUtc();
  return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}

Future<void> showCreateOrEditLifeAreaDialog(
  BuildContext context,
  WidgetRef ref, {
  LifeArea? existing,
}) {
  return showDialog<void>(
    context: context,
    builder: (_) => _LifeAreaDialog(existing: existing),
  );
}

class _LifeAreaDialog extends ConsumerStatefulWidget {
  const _LifeAreaDialog({this.existing});

  final LifeArea? existing;

  @override
  ConsumerState<_LifeAreaDialog> createState() => _LifeAreaDialogState();
}

class _LifeAreaDialogState extends ConsumerState<_LifeAreaDialog> {
  late final TextEditingController _nameController;
  late final TextEditingController _descController;
  String? _error;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.existing?.name ?? '');
    _descController = TextEditingController(
      text: widget.existing?.description ?? '',
    );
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
      title: existing == null ? 'New life area' : 'Edit life area',
      subtitle: 'Organize strategic commitments by domain.',
      icon: LifeOsIcons.lifeArea,
      maxWidth: 440,
      actions: [
        SecondaryButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        PrimaryButton(
          onPressed: () async {
            final name = _nameController.text.trim();
            if (name.isEmpty) {
              setState(() => _error = 'Name is required.');
              return;
            }
            final repo = ref.read(goalsRepositoryProvider);
            final now = ref.read(clockProvider).nowUtc();
            if (existing == null) {
              await repo.createLifeArea(
                id: ref.read(idGeneratorProvider).nextId(),
                name: name,
                description: _descController.text,
                now: now,
              );
            } else {
              await repo.updateLifeArea(
                id: existing.id,
                name: name,
                description: _descController.text,
                colorHex: existing.colorHex,
                sortOrder: existing.sortOrder,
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
            decoration: const InputDecoration(
              labelText: 'Name',
              hintText: 'e.g. Career, Physics, Health',
            ),
          ),
          const SizedBox(height: LifeOsTokens.spaceMd),
          TextField(
            controller: _descController,
            maxLines: 2,
            decoration: const InputDecoration(
              labelText: 'Description (optional)',
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: LifeOsTokens.spaceSm),
            Text(
              _error!,
              style: LifeOsTokens.bodySmall(color: surfaces.error),
            ),
          ],
        ],
      ),
    );
  }
}

Future<void> showManageLifeAreasSheet(BuildContext context) async {
  await showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (sheetContext) {
      return Consumer(
        builder: (context, ref, _) {
          final areasAsync = ref.watch(lifeAreasStreamProvider);
          final surfaces = LifeOsSurfaceColors.of(context);

          return LifeOsBottomSheet(
            title: 'Life areas',
            subtitle: 'Organize long-term goals across core domains',
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: PrimaryButton(
                    icon: LifeOsIcons.add,
                    onPressed: () =>
                        showCreateOrEditLifeAreaDialog(context, ref),
                    child: const Text('Add area'),
                  ),
                ),
                const SizedBox(height: LifeOsTokens.spaceMd),
                areasAsync.when(
                  data: (areas) {
                    if (areas.isEmpty) {
                      return const EmptyState(
                        icon: LifeOsIcons.lifeArea,
                        title: 'No life areas yet',
                        subtitle:
                            'Add domains like Career, Physics, Faith, or Health '
                            'to organize your commitments.',
                      );
                    }
                    return ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 360),
                      child: ListView.separated(
                        shrinkWrap: true,
                        itemCount: areas.length,
                        separatorBuilder: (_, _) =>
                            const SizedBox(height: LifeOsTokens.spaceSm),
                        itemBuilder: (context, index) {
                          final area = areas[index];
                          return ElevatedCard(
                            borderRadius: LifeOsTokens.borderRadius(
                              LifeOsTokens.radiusMd,
                            ),
                            padding: const EdgeInsetsDirectional.symmetric(
                              horizontal: LifeOsTokens.spaceMd,
                              vertical: LifeOsTokens.spaceSm,
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  LifeOsIcons.lifeArea,
                                  size: 16,
                                  color: surfaces.accentSecondary,
                                ),
                                const SizedBox(width: LifeOsTokens.spaceMdSm),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(area.name),
                                      if (area.description.isNotEmpty)
                                        Text(
                                          area.description,
                                          style: LifeOsTokens.caption(
                                            color: surfaces.textMuted,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                                LifeOsIconButton(
                                  icon: LifeOsIcons.edit,
                                  tooltip: 'Edit life area',
                                  size: 32,
                                  iconSize: 15,
                                  showBorder: false,
                                  backgroundColor: Colors.transparent,
                                  onPressed: () =>
                                      showCreateOrEditLifeAreaDialog(
                                        context,
                                        ref,
                                        existing: area,
                                      ),
                                ),
                                LifeOsIconButton(
                                  icon: LifeOsIcons.delete,
                                  tooltip: 'Remove life area',
                                  size: 32,
                                  iconSize: 15,
                                  showBorder: false,
                                  color: surfaces.error,
                                  backgroundColor: Colors.transparent,
                                  onPressed: () async {
                                    await ref
                                        .read(goalsRepositoryProvider)
                                        .softDeleteLifeArea(
                                          id: area.id,
                                          now: ref
                                              .read(clockProvider)
                                              .nowUtc(),
                                        );
                                  },
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    );
                  },
                  loading: () => const LoadingSkeleton(height: 60),
                  error: (e, _) => Text('Failed to load life areas: $e'),
                ),
              ],
            ),
          );
        },
      );
    },
  );
}

Future<StrategicGoal?> showCreateGoalDialog(
  BuildContext context,
  WidgetRef ref,
  List<LifeArea> lifeAreas,
) {
  return showDialog<StrategicGoal?>(
    context: context,
    builder: (_) => _CreateGoalDialog(lifeAreas: lifeAreas),
  );
}

class _CreateGoalDialog extends ConsumerStatefulWidget {
  const _CreateGoalDialog({required this.lifeAreas});

  final List<LifeArea> lifeAreas;

  @override
  ConsumerState<_CreateGoalDialog> createState() => _CreateGoalDialogState();
}

class _CreateGoalDialogState extends ConsumerState<_CreateGoalDialog> {
  final _titleController = TextEditingController();
  final _descController = TextEditingController();
  final _rationaleController = TextEditingController();
  String? _selectedAreaId;
  DateTime? _targetDate;
  String? _error;

  @override
  void dispose() {
    _titleController.dispose();
    _descController.dispose();
    _rationaleController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final surfaces = LifeOsSurfaceColors.of(context);

    return CustomDialog(
      title: 'New strategic goal',
      subtitle: 'Locked at v1 upon creation to protect your direction.',
      icon: LifeOsIcons.locked,
      maxWidth: 520,
      actions: [
        SecondaryButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        PrimaryButton(
          icon: LifeOsIcons.locked,
          onPressed: () async {
            try {
              final goal = await ref
                  .read(goalLockingEngineProvider)
                  .createGoal(
                    title: _titleController.text,
                    description: _descController.text,
                    rationale: _rationaleController.text,
                    lifeAreaId: _selectedAreaId,
                    targetDate: _targetDate,
                  );
              if (context.mounted) Navigator.of(context).pop(goal);
            } on GoalLockingException catch (e) {
              if (mounted) setState(() => _error = e.message);
            }
          },
          child: const Text('Create & lock'),
        ),
      ],
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _GovernanceNotice(
            icon: LifeOsIcons.shieldCheck,
            color: surfaces.accentPrimary,
            text:
                'Once saved, this commitment is locked at v1. Future changes '
                'require a formal change request or documented emergency exception.',
          ),
          const SizedBox(height: LifeOsTokens.spaceMd),
          TextField(
            controller: _titleController,
            autofocus: true,
            decoration: const InputDecoration(
              labelText: 'Title',
              hintText: 'Clear long-term commitment',
            ),
          ),
          const SizedBox(height: LifeOsTokens.spaceMd),
          DropdownButtonFormField<String?>(
            initialValue: _selectedAreaId,
            decoration: const InputDecoration(
              labelText: 'Life area (optional)',
            ),
            items: [
              const DropdownMenuItem<String?>(
                value: null,
                child: Text('None'),
              ),
              for (final area in widget.lifeAreas)
                DropdownMenuItem<String?>(
                  value: area.id,
                  child: Text(area.name),
                ),
            ],
            onChanged: (value) => setState(() => _selectedAreaId = value),
          ),
          const SizedBox(height: LifeOsTokens.spaceMd),
          TextField(
            controller: _descController,
            maxLines: 2,
            decoration: const InputDecoration(labelText: 'Description'),
          ),
          const SizedBox(height: LifeOsTokens.spaceMd),
          TextField(
            controller: _rationaleController,
            maxLines: 2,
            decoration: const InputDecoration(
              labelText: 'Why this matters (rationale)',
            ),
          ),
          const SizedBox(height: LifeOsTokens.spaceMd),
          Row(
            children: [
              Icon(
                LifeOsIcons.calendar,
                size: 16,
                color: surfaces.textMuted,
              ),
              const SizedBox(width: LifeOsTokens.spaceSm),
              Expanded(
                child: Text(
                  _targetDate == null
                      ? 'Target date: not set'
                      : 'Target date: ${formatShortDate(_targetDate!)}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
              GhostButton(
                color: surfaces.accentPrimary,
                onPressed: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate:
                        _targetDate ??
                        DateTime.now().add(const Duration(days: 180)),
                    firstDate: DateTime(2020),
                    lastDate: DateTime(2100),
                  );
                  if (picked != null && mounted) {
                    setState(() => _targetDate = picked.toUtc());
                  }
                },
                child: const Text('Pick date'),
              ),
              if (_targetDate != null)
                LifeOsIconButton(
                  icon: LifeOsIcons.close,
                  tooltip: 'Clear date',
                  size: 30,
                  iconSize: 14,
                  showBorder: false,
                  backgroundColor: Colors.transparent,
                  onPressed: () => setState(() => _targetDate = null),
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

Future<void> showSubmitChangeRequestDialog(
  BuildContext context,
  WidgetRef ref,
  StrategicGoal goal,
  List<LifeArea> lifeAreas,
) {
  return showDialog<void>(
    context: context,
    builder: (_) =>
        _SubmitChangeRequestDialog(goal: goal, lifeAreas: lifeAreas),
  );
}

class _SubmitChangeRequestDialog extends ConsumerStatefulWidget {
  const _SubmitChangeRequestDialog({
    required this.goal,
    required this.lifeAreas,
  });

  final StrategicGoal goal;
  final List<LifeArea> lifeAreas;

  @override
  ConsumerState<_SubmitChangeRequestDialog> createState() =>
      _SubmitChangeRequestDialogState();
}

class _SubmitChangeRequestDialogState
    extends ConsumerState<_SubmitChangeRequestDialog> {
  late final TextEditingController _titleController;
  late final TextEditingController _descController;
  late final TextEditingController _rationaleController;
  final _reasonController = TextEditingController();
  late GoalStatus _status;
  late String? _lifeAreaId;
  late DateTime? _targetDate;
  String? _error;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.goal.title);
    _descController = TextEditingController(text: widget.goal.description);
    _rationaleController = TextEditingController(text: widget.goal.rationale);
    _status = widget.goal.status;
    _lifeAreaId = widget.goal.lifeAreaId;
    _targetDate = widget.goal.targetDate;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descController.dispose();
    _rationaleController.dispose();
    _reasonController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final goal = widget.goal;
    final surfaces = LifeOsSurfaceColors.of(context);

    return CustomDialog(
      title: 'Formal change request',
      subtitle: 'Goal remains locked at v${goal.currentVersion} pending review',
      icon: LifeOsIcons.changeRequest,
      maxWidth: 540,
      actions: [
        SecondaryButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        PrimaryButton(
          icon: LifeOsIcons.send,
          onPressed: () async {
            final patch = _buildPatchDiff(
              goal,
              title: _titleController.text,
              description: _descController.text,
              rationale: _rationaleController.text,
              lifeAreaId: _lifeAreaId,
              targetDate: _targetDate,
              status: _status,
            );
            try {
              await ref
                  .read(goalLockingEngineProvider)
                  .submitChangeRequest(
                    goalId: goal.id,
                    patch: patch,
                    reason: _reasonController.text,
                  );
              if (context.mounted) Navigator.of(context).pop();
            } on GoalLockingException catch (e) {
              if (mounted) setState(() => _error = e.message);
            }
          },
          child: const Text('Submit request'),
        ),
      ],
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _GovernanceNotice(
            icon: LifeOsIcons.locked,
            color: surfaces.accentSecondary,
            text:
                'Non-emergency amendments require approval during a structured '
                'monthly review session.',
          ),
          const SizedBox(height: LifeOsTokens.spaceMd),
          Text(
            'PROPOSED REVISION',
            style: LifeOsTokens.sectionOverline(color: surfaces.textMuted),
          ),
          const SizedBox(height: LifeOsTokens.spaceSm),
          TextField(
            controller: _titleController,
            decoration: const InputDecoration(labelText: 'Proposed title'),
          ),
          const SizedBox(height: LifeOsTokens.spaceMd),
          TextField(
            controller: _descController,
            maxLines: 2,
            decoration: const InputDecoration(
              labelText: 'Proposed description',
            ),
          ),
          const SizedBox(height: LifeOsTokens.spaceMd),
          TextField(
            controller: _rationaleController,
            maxLines: 2,
            decoration: const InputDecoration(
              labelText: 'Proposed rationale',
            ),
          ),
          const SizedBox(height: LifeOsTokens.spaceMd),
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<GoalStatus>(
                  initialValue: _status,
                  decoration: const InputDecoration(labelText: 'Status'),
                  items: [
                    for (final s in GoalStatus.values)
                      DropdownMenuItem(value: s, child: Text(s.label)),
                  ],
                  onChanged: (value) {
                    if (value != null) setState(() => _status = value);
                  },
                ),
              ),
              const SizedBox(width: LifeOsTokens.spaceSm),
              Expanded(
                child: DropdownButtonFormField<String?>(
                  initialValue: _lifeAreaId,
                  decoration: const InputDecoration(labelText: 'Life area'),
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('None'),
                    ),
                    for (final area in widget.lifeAreas)
                      DropdownMenuItem<String?>(
                        value: area.id,
                        child: Text(area.name),
                      ),
                  ],
                  onChanged: (value) => setState(() => _lifeAreaId = value),
                ),
              ),
            ],
          ),
          const SizedBox(height: LifeOsTokens.spaceMdSm),
          Row(
            children: [
              Expanded(
                child: Text(
                  _targetDate == null
                      ? 'Target date: not set'
                      : 'Target date: ${formatShortDate(_targetDate!)}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
              GhostButton(
                color: surfaces.accentPrimary,
                onPressed: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate:
                        _targetDate ??
                        DateTime.now().add(const Duration(days: 180)),
                    firstDate: DateTime(2020),
                    lastDate: DateTime(2100),
                  );
                  if (picked != null && mounted) {
                    setState(() => _targetDate = picked.toUtc());
                  }
                },
                child: const Text('Pick date'),
              ),
              if (_targetDate != null)
                LifeOsIconButton(
                  icon: LifeOsIcons.close,
                  tooltip: 'Clear date',
                  size: 30,
                  iconSize: 14,
                  showBorder: false,
                  backgroundColor: Colors.transparent,
                  onPressed: () => setState(() => _targetDate = null),
                ),
            ],
          ),
          const SizedBox(height: LifeOsTokens.spaceMd),
          Text(
            'JUSTIFICATION (REQUIRED)',
            style: LifeOsTokens.sectionOverline(color: surfaces.warning),
          ),
          const SizedBox(height: LifeOsTokens.spaceSm),
          TextField(
            controller: _reasonController,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'Reason for change',
              hintText:
                  'Explain why this strategic commitment should change (min 10 characters).',
            ),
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

Future<void> showEmergencyChangeDialog(
  BuildContext context,
  WidgetRef ref,
  StrategicGoal goal,
) {
  return showDialog<void>(
    context: context,
    builder: (_) => _EmergencyChangeDialog(goal: goal),
  );
}

class _EmergencyChangeDialog extends ConsumerStatefulWidget {
  const _EmergencyChangeDialog({required this.goal});

  final StrategicGoal goal;

  @override
  ConsumerState<_EmergencyChangeDialog> createState() =>
      _EmergencyChangeDialogState();
}

class _EmergencyChangeDialogState
    extends ConsumerState<_EmergencyChangeDialog> {
  var _category = EmergencyCategory.healthMedical;
  late GoalStatus _status;
  late final TextEditingController _titleController;
  final _justificationController = TextEditingController();
  String? _error;

  @override
  void initState() {
    super.initState();
    _status = widget.goal.status == GoalStatus.active
        ? GoalStatus.paused
        : widget.goal.status;
    _titleController = TextEditingController(text: widget.goal.title);
  }

  @override
  void dispose() {
    _titleController.dispose();
    _justificationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final goal = widget.goal;
    final surfaces = LifeOsSurfaceColors.of(context);

    return CustomDialog(
      title: 'Emergency exception',
      subtitle: 'Applies immediately and writes permanently to audit history',
      icon: LifeOsIcons.emergency,
      maxWidth: 500,
      actions: [
        SecondaryButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        PrimaryButton(
          color: surfaces.error,
          foregroundColor: Colors.white,
          icon: LifeOsIcons.emergency,
          onPressed: () async {
            final patch = _buildPatchDiff(
              goal,
              title: _titleController.text,
              description: goal.description,
              rationale: goal.rationale,
              lifeAreaId: goal.lifeAreaId,
              targetDate: goal.targetDate,
              status: _status,
            );
            try {
              await ref
                  .read(goalLockingEngineProvider)
                  .applyEmergencyChange(
                    goalId: goal.id,
                    category: _category,
                    patch: patch,
                    justification: _justificationController.text,
                  );
              if (context.mounted) Navigator.of(context).pop();
            } on GoalLockingException catch (e) {
              if (mounted) setState(() => _error = e.message);
            }
          },
          child: const Text('Apply emergency change'),
        ),
      ],
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _GovernanceNotice(
            icon: LifeOsIcons.emergency,
            color: surfaces.error,
            text:
                'Reserved for health, safety, or serious unexpected life '
                'circumstances. Logged permanently in version and audit history.',
          ),
          const SizedBox(height: LifeOsTokens.spaceMd),
          DropdownButtonFormField<EmergencyCategory>(
            initialValue: _category,
            decoration: const InputDecoration(
              labelText: 'Emergency category',
            ),
            items: [
              for (final c in EmergencyCategory.values)
                DropdownMenuItem(value: c, child: Text(c.label)),
            ],
            onChanged: (value) {
              if (value != null) setState(() => _category = value);
            },
          ),
          const SizedBox(height: LifeOsTokens.spaceMd),
          DropdownButtonFormField<GoalStatus>(
            initialValue: _status,
            decoration: const InputDecoration(labelText: 'Updated status'),
            items: [
              for (final s in GoalStatus.values)
                DropdownMenuItem(value: s, child: Text(s.label)),
            ],
            onChanged: (value) {
              if (value != null) setState(() => _status = value);
            },
          ),
          const SizedBox(height: LifeOsTokens.spaceMd),
          TextField(
            controller: _titleController,
            decoration: const InputDecoration(
              labelText: 'Updated title (if changing)',
            ),
          ),
          const SizedBox(height: LifeOsTokens.spaceMd),
          TextField(
            controller: _justificationController,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'Documented justification (required)',
              hintText:
                  'Describe the health, safety, or unexpected circumstance '
                  '(min 10 characters).',
            ),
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

Future<void> showReviewChangeRequestDialog(
  BuildContext context,
  WidgetRef ref,
  GoalChangeRequest request,
) {
  return showDialog<void>(
    context: context,
    builder: (_) => _ReviewChangeRequestDialog(request: request),
  );
}

class _ReviewChangeRequestDialog extends ConsumerStatefulWidget {
  const _ReviewChangeRequestDialog({required this.request});

  final GoalChangeRequest request;

  @override
  ConsumerState<_ReviewChangeRequestDialog> createState() =>
      _ReviewChangeRequestDialogState();
}

class _ReviewChangeRequestDialogState
    extends ConsumerState<_ReviewChangeRequestDialog> {
  final _noteController = TextEditingController();
  var _isMonthlyReviewSession = false;
  String? _error;

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final request = widget.request;
    final changes = request.patch.describeChanges();
    final surfaces = LifeOsSurfaceColors.of(context);
    final l10n = AppLocalizations.of(context);

    return CustomDialog(
      title: 'Review change request',
      subtitle: l10n.goalsReviewDecisionSubtitle,
      icon: LifeOsIcons.reviews,
      maxWidth: 480,
      actions: [
        SecondaryButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Close'),
        ),
        SecondaryButton(
          borderColor: surfaces.error.withValues(alpha: 0.4),
          foregroundColor: surfaces.error,
          onPressed: () async {
            try {
              await ref
                  .read(goalLockingEngineProvider)
                  .reviewChangeRequest(
                    requestId: request.id,
                    approve: false,
                    reviewNote: _noteController.text,
                    isMonthlyReviewSession: _isMonthlyReviewSession,
                  );
              if (context.mounted) Navigator.of(context).pop();
            } on GoalLockingException catch (e) {
              if (mounted) setState(() => _error = e.message);
            }
          },
          child: const Text('Reject'),
        ),
        PrimaryButton(
          icon: LifeOsIcons.check,
          onPressed: () async {
            try {
              await ref
                  .read(goalLockingEngineProvider)
                  .reviewChangeRequest(
                    requestId: request.id,
                    approve: true,
                    reviewNote: _noteController.text,
                    isMonthlyReviewSession: _isMonthlyReviewSession,
                  );
              if (context.mounted) Navigator.of(context).pop();
            } on GoalLockingException catch (e) {
              if (mounted) setState(() => _error = e.message);
            }
          },
          child: const Text('Approve'),
        ),
      ],
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'REQUESTED CHANGES',
            style: LifeOsTokens.sectionOverline(color: surfaces.textMuted),
          ),
          const SizedBox(height: 6),
          for (final change in changes)
            Padding(
              padding: const EdgeInsetsDirectional.only(bottom: 2),
              child: Text('• $change'),
            ),
          const SizedBox(height: LifeOsTokens.spaceMd),
          Text(
            'REASON',
            style: LifeOsTokens.sectionOverline(color: surfaces.textMuted),
          ),
          const SizedBox(height: 4),
          Text(request.reason, style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: LifeOsTokens.spaceMd),
          CheckboxListTile(
            contentPadding: EdgeInsetsDirectional.zero,
            controlAffinity: ListTileControlAffinity.leading,
            value: _isMonthlyReviewSession,
            onChanged: (value) =>
                setState(() => _isMonthlyReviewSession = value ?? false),
            title: const Text('Approving as part of a monthly review'),
            subtitle: Text(
              'Required for non-emergency goal changes.',
              style: LifeOsTokens.caption(color: surfaces.textMuted),
            ),
          ),
          const SizedBox(height: LifeOsTokens.spaceSm),
          TextField(
            controller: _noteController,
            maxLines: 2,
            decoration: const InputDecoration(
              labelText: 'Review note (optional)',
            ),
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

Future<void> showAddMetricDialog(
  BuildContext context,
  WidgetRef ref,
  String goalId,
) {
  return showDialog<void>(
    context: context,
    builder: (_) => _AddMetricDialog(goalId: goalId),
  );
}

class _AddMetricDialog extends ConsumerStatefulWidget {
  const _AddMetricDialog({required this.goalId});

  final String goalId;

  @override
  ConsumerState<_AddMetricDialog> createState() => _AddMetricDialogState();
}

class _AddMetricDialogState extends ConsumerState<_AddMetricDialog> {
  final _nameController = TextEditingController();
  final _targetController = TextEditingController();
  final _unitController = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _nameController.dispose();
    _targetController.dispose();
    _unitController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final surfaces = LifeOsSurfaceColors.of(context);

    return CustomDialog(
      title: 'Add measurable outcome',
      subtitle: 'Track numeric progress without unlocking the goal.',
      icon: LifeOsIcons.goals,
      maxWidth: 440,
      actions: [
        SecondaryButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        PrimaryButton(
          icon: LifeOsIcons.add,
          onPressed: () async {
            final name = _nameController.text.trim();
            final target = double.tryParse(_targetController.text.trim());
            if (name.isEmpty) {
              setState(() => _error = 'Name is required.');
              return;
            }
            if (target == null || target <= 0) {
              setState(() => _error = 'Enter a positive numeric target value.');
              return;
            }
            await ref
                .read(goalsRepositoryProvider)
                .addGoalMetric(
                  id: ref.read(idGeneratorProvider).nextId(),
                  goalId: widget.goalId,
                  name: name,
                  unit: _unitController.text,
                  targetValue: target,
                  now: ref.read(clockProvider).nowUtc(),
                );
            if (context.mounted) Navigator.of(context).pop();
          },
          child: const Text('Add'),
        ),
      ],
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _nameController,
            autofocus: true,
            decoration: const InputDecoration(
              labelText: 'Metric name',
              hintText: 'e.g. Mock exams completed',
            ),
          ),
          const SizedBox(height: LifeOsTokens.spaceMd),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _targetController,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Target value',
                  ),
                ),
              ),
              const SizedBox(width: LifeOsTokens.spaceSm),
              Expanded(
                child: TextField(
                  controller: _unitController,
                  decoration: const InputDecoration(
                    labelText: 'Unit (optional)',
                    hintText: 'hours, pages...',
                  ),
                ),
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

Future<void> showUpdateMetricProgressDialog(
  BuildContext context,
  WidgetRef ref,
  GoalMetric metric,
) {
  return showDialog<void>(
    context: context,
    builder: (_) => _UpdateMetricProgressDialog(metric: metric),
  );
}

class _UpdateMetricProgressDialog extends ConsumerStatefulWidget {
  const _UpdateMetricProgressDialog({required this.metric});

  final GoalMetric metric;

  @override
  ConsumerState<_UpdateMetricProgressDialog> createState() =>
      _UpdateMetricProgressDialogState();
}

class _UpdateMetricProgressDialogState
    extends ConsumerState<_UpdateMetricProgressDialog> {
  late final TextEditingController _valueController;
  String? _error;

  @override
  void initState() {
    super.initState();
    _valueController = TextEditingController(
      text: widget.metric.currentValue.toString(),
    );
  }

  @override
  void dispose() {
    _valueController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final metric = widget.metric;
    final surfaces = LifeOsSurfaceColors.of(context);

    return CustomDialog(
      title: 'Log progress',
      subtitle: metric.name,
      icon: LifeOsIcons.trendingUp,
      maxWidth: 400,
      actions: [
        SecondaryButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        PrimaryButton(
          icon: LifeOsIcons.save,
          onPressed: () async {
            final value = double.tryParse(_valueController.text.trim());
            if (value == null || value < 0) {
              setState(() => _error = 'Enter a valid non-negative value.');
              return;
            }
            await ref
                .read(goalsRepositoryProvider)
                .recordMetricProgress(
                  metricId: metric.id,
                  currentValue: value,
                  now: ref.read(clockProvider).nowUtc(),
                );
            if (context.mounted) Navigator.of(context).pop();
          },
          child: const Text('Save progress'),
        ),
      ],
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _valueController,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(
              decimal: true,
            ),
            decoration: InputDecoration(
              labelText: metric.unit.isEmpty
                  ? 'Current value (target: ${metric.targetValue})'
                  : 'Current value in ${metric.unit} (target: ${metric.targetValue})',
            ),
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

class _GovernanceNotice extends StatelessWidget {
  const _GovernanceNotice({
    required this.icon,
    required this.color,
    required this.text,
  });

  final IconData icon;
  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsetsDirectional.all(LifeOsTokens.spaceMdSm),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: LifeOsTokens.borderRadius(LifeOsTokens.radiusMd),
        border: Border.all(color: color.withValues(alpha: 0.25), width: 1),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: LifeOsTokens.spaceSm),
          Expanded(
            child: Text(
              text,
              style: LifeOsTokens.caption(
                color: color,
                size: 11.5,
                weight: LifeOsTokens.weightMedium,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

GoalChangePatch _buildPatchDiff(
  StrategicGoal original, {
  required String title,
  required String description,
  required String rationale,
  required String? lifeAreaId,
  required DateTime? targetDate,
  required GoalStatus status,
}) {
  final trimmedTitle = title.trim();
  final trimmedDesc = description.trim();
  final trimmedRationale = rationale.trim();

  return GoalChangePatch(
    title: trimmedTitle != original.title ? trimmedTitle : null,
    description: trimmedDesc != original.description ? trimmedDesc : null,
    rationale: trimmedRationale != original.rationale ? trimmedRationale : null,
    lifeAreaId: lifeAreaId != original.lifeAreaId ? lifeAreaId : null,
    clearLifeArea: lifeAreaId == null && original.lifeAreaId != null,
    targetDate:
        targetDate != null && targetDate.toUtc() != original.targetDate?.toUtc()
        ? targetDate.toUtc()
        : null,
    clearTargetDate: targetDate == null && original.targetDate != null,
    status: status != original.status ? status : null,
  );
}
