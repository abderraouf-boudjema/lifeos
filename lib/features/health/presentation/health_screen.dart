import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/core_providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/date_key.dart';
import '../../../core/widgets/lifeos_widgets.dart';
import '../data/health_repository.dart';
import 'widgets/body_recovery_view.dart';
import 'widgets/fitness_workspace_view.dart';
import 'widgets/running_workspace_view.dart';

/// Private, strictly local-only Health vault.
/// Health records never appear on public dashboards or external analytics.
class HealthScreen extends ConsumerWidget {
  const HealthScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return DefaultTabController(
      length: 8,
      child: Align(
        alignment: AlignmentDirectional.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: LifeOsTokens.maxContentWidth,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(
                  LifeOsTokens.spaceLg,
                  LifeOsTokens.spaceLg,
                  LifeOsTokens.spaceLg,
                  LifeOsTokens.spaceMd,
                ),
                child: ModuleHeroBanner(
                  assetPath: 'assets/images/health_banner.jpg',
                  overline: 'Module · Private Vault',
                  title: 'Health',
                  subtitle:
                      'Strictly local-only. Never shown on dashboards, search, or external analytics.',
                  accentColor: LifeOsTokens.accentHealth,
                  badge: Container(
                    padding: const EdgeInsetsDirectional.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: LifeOsTokens.accentHealth.withValues(alpha: 0.14),
                      borderRadius: LifeOsTokens.borderRadius(
                        LifeOsTokens.radiusFull,
                      ),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          LifeOsIcons.shieldCheck,
                          size: 11,
                          color: LifeOsTokens.accentHealth,
                        ),
                        SizedBox(width: 4),
                        Text(
                          'Local only',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: LifeOsTokens.accentHealth,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const Padding(
                padding: EdgeInsetsDirectional.symmetric(
                  horizontal: LifeOsTokens.spaceLg,
                ),
                child: TabBar(
                  isScrollable: true,
                  tabAlignment: TabAlignment.start,
                  tabs: [
                    Tab(text: 'Running'),
                    Tab(text: 'Fitness'),
                    Tab(text: 'Body Metrics'),
                    Tab(text: 'Recovery'),
                    Tab(text: 'Appointments'),
                    Tab(text: 'Medications'),
                    Tab(text: 'Health tasks'),
                    Tab(text: 'Records'),
                  ],
                ),
              ),
              const Expanded(
                child: TabBarView(
                  children: [
                    RunningWorkspaceView(),
                    FitnessWorkspaceView(),
                    BodyMetricsView(),
                    RecoveryLoadView(),
                    _AppointmentsTab(),
                    _MedicationsTab(),
                    _HealthTasksTab(),
                    _RecordsTab(),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AppointmentsTab extends ConsumerWidget {
  const _AppointmentsTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(healthAppointmentsProvider);
    final surfaces = LifeOsSurfaceColors.of(context);

    return ListView(
      padding: const EdgeInsetsDirectional.all(LifeOsTokens.spaceLg),
      children: [
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: PrimaryButton(
            color: LifeOsTokens.accentHealth,
            foregroundColor: LifeOsTokens.bgPrimary,
            onPressed: () => showDialog<void>(
              context: context,
              builder: (_) => const _AddAppointmentDialog(),
            ),
            icon: LifeOsIcons.add,
            child: const Text('Add appointment'),
          ),
        ),
        const SizedBox(height: LifeOsTokens.spaceMd),
        async.when(
          data: (items) {
            if (items.isEmpty) {
              return const ElevatedCard(
                padding: EdgeInsetsDirectional.all(LifeOsTokens.spaceXl),
                child: EmptyState(
                  icon: LifeOsIcons.appointment,
                  iconColor: LifeOsTokens.accentHealth,
                  title: 'No appointments recorded',
                  subtitle: 'Keep upcoming medical visits organized privately.',
                ),
              );
            }
            return Column(
              children: [
                for (int i = 0; i < items.length; i++) ...[
                  if (i > 0) const SizedBox(height: LifeOsTokens.spaceSm),
                  ElevatedCard(
                    padding: const EdgeInsetsDirectional.symmetric(
                      horizontal: LifeOsTokens.spaceMd,
                      vertical: LifeOsTokens.spaceMdSm,
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          LifeOsIcons.appointment,
                          size: 16,
                          color: LifeOsTokens.accentHealth,
                        ),
                        const SizedBox(width: LifeOsTokens.spaceMdSm),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                items[i].title,
                                style: Theme.of(context).textTheme.titleSmall,
                              ),
                              Text(
                                '${formatDateKey(items[i].scheduledAt.toLocal())} · ${items[i].status}'
                                '${items[i].provider != null ? ' · ${items[i].provider}' : ''}',
                                style: LifeOsTokens.caption(
                                  color: surfaces.textMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (items[i].status == 'upcoming')
                          GhostButton(
                            color: LifeOsTokens.accentHealth,
                            onPressed: () => ref
                                .read(healthRepositoryProvider)
                                .markAppointmentStatus(
                                  id: items[i].id,
                                  status: 'completed',
                                  now: ref.read(clockProvider).nowUtc(),
                                ),
                            child: const Text('Mark done'),
                          ),
                      ],
                    ),
                  ),
                ],
              ],
            );
          },
          loading: () => const LoadingSkeleton(height: 80),
          error: (e, _) => Text('Unable to load appointments: $e'),
        ),
      ],
    );
  }
}

class _MedicationsTab extends ConsumerWidget {
  const _MedicationsTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(healthMedicationsProvider);
    final surfaces = LifeOsSurfaceColors.of(context);

    return ListView(
      padding: const EdgeInsetsDirectional.all(LifeOsTokens.spaceLg),
      children: [
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: PrimaryButton(
            color: LifeOsTokens.accentHealth,
            foregroundColor: LifeOsTokens.bgPrimary,
            onPressed: () => showDialog<void>(
              context: context,
              builder: (_) => const _AddMedicationDialog(),
            ),
            icon: LifeOsIcons.add,
            child: const Text('Add medication'),
          ),
        ),
        const SizedBox(height: LifeOsTokens.spaceMd),
        async.when(
          data: (items) {
            if (items.isEmpty) {
              return const ElevatedCard(
                padding: EdgeInsetsDirectional.all(LifeOsTokens.spaceXl),
                child: EmptyState(
                  icon: LifeOsIcons.medication,
                  iconColor: LifeOsTokens.accentHealth,
                  title: 'No medication entries',
                  subtitle: 'Store dosage and reminder preferences locally.',
                ),
              );
            }
            return Column(
              children: [
                for (int i = 0; i < items.length; i++) ...[
                  if (i > 0) const SizedBox(height: LifeOsTokens.spaceSm),
                  ElevatedCard(
                    padding: const EdgeInsetsDirectional.symmetric(
                      horizontal: LifeOsTokens.spaceMd,
                      vertical: LifeOsTokens.spaceMdSm,
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          LifeOsIcons.medication,
                          size: 16,
                          color: LifeOsTokens.accentHealth,
                        ),
                        const SizedBox(width: LifeOsTokens.spaceMdSm),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                items[i].name,
                                style: Theme.of(context).textTheme.titleSmall,
                              ),
                              Text(
                                [
                                  if (items[i].dosage.isNotEmpty)
                                    items[i].dosage,
                                  if (items[i].schedule.isNotEmpty)
                                    items[i].schedule,
                                  items[i].reminderEnabled
                                      ? 'Reminder enabled'
                                      : 'No reminder',
                                ].join(' · '),
                                style: LifeOsTokens.caption(
                                  color: surfaces.textMuted,
                                ),
                              ),
                            ],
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
          error: (e, _) => Text('Unable to load medications: $e'),
        ),
      ],
    );
  }
}

class _HealthTasksTab extends ConsumerWidget {
  const _HealthTasksTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(healthTasksProvider);

    return ListView(
      padding: const EdgeInsetsDirectional.all(LifeOsTokens.spaceLg),
      children: [
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: PrimaryButton(
            color: LifeOsTokens.accentHealth,
            foregroundColor: LifeOsTokens.bgPrimary,
            onPressed: () => showDialog<void>(
              context: context,
              builder: (_) => const _AddHealthTaskDialog(),
            ),
            icon: LifeOsIcons.add,
            child: const Text('Add health task'),
          ),
        ),
        const SizedBox(height: LifeOsTokens.spaceMd),
        async.when(
          data: (items) {
            if (items.isEmpty) {
              return const ElevatedCard(
                padding: EdgeInsetsDirectional.all(LifeOsTokens.spaceXl),
                child: EmptyState(
                  icon: LifeOsIcons.healthTask,
                  iconColor: LifeOsTokens.accentHealth,
                  title: 'No health tasks',
                  subtitle: 'Track private health-related follow-ups here.',
                ),
              );
            }
            return Column(
              children: [
                for (int i = 0; i < items.length; i++) ...[
                  if (i > 0) const SizedBox(height: LifeOsTokens.spaceSm),
                  TaskTile(
                    title: items[i].title,
                    dueDate: items[i].dueDate,
                    isCompleted: items[i].isCompleted,
                    onToggle: (value) => ref
                        .read(healthRepositoryProvider)
                        .toggleTask(
                          id: items[i].id,
                          isCompleted: value ?? false,
                          now: ref.read(clockProvider).nowUtc(),
                        ),
                  ),
                ],
              ],
            );
          },
          loading: () => const LoadingSkeleton(height: 80),
          error: (e, _) => Text('Unable to load health tasks: $e'),
        ),
      ],
    );
  }
}

class _RecordsTab extends ConsumerWidget {
  const _RecordsTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(healthRecordsProvider);
    final surfaces = LifeOsSurfaceColors.of(context);

    return ListView(
      padding: const EdgeInsetsDirectional.all(LifeOsTokens.spaceLg),
      children: [
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: PrimaryButton(
            color: LifeOsTokens.accentHealth,
            foregroundColor: LifeOsTokens.bgPrimary,
            onPressed: () => showDialog<void>(
              context: context,
              builder: (_) => const _AddRecordDialog(),
            ),
            icon: LifeOsIcons.add,
            child: const Text('Add record'),
          ),
        ),
        const SizedBox(height: LifeOsTokens.spaceMd),
        async.when(
          data: (items) {
            if (items.isEmpty) {
              return const ElevatedCard(
                padding: EdgeInsetsDirectional.all(LifeOsTokens.spaceXl),
                child: EmptyState(
                  icon: LifeOsIcons.healthRecord,
                  iconColor: LifeOsTokens.accentHealth,
                  title: 'No health records yet',
                  subtitle: 'Keep personal lab results and notes strictly local.',
                ),
              );
            }
            return Column(
              children: [
                for (int i = 0; i < items.length; i++) ...[
                  if (i > 0) const SizedBox(height: LifeOsTokens.spaceSm),
                  ElevatedCard(
                    padding: const EdgeInsetsDirectional.all(
                      LifeOsTokens.cardContentPadding,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          items[i].title,
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${items[i].recordDate} · ${items[i].category}',
                          style: LifeOsTokens.caption(
                            color: surfaces.textMuted,
                          ),
                        ),
                        if (items[i].details.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Text(
                            items[i].details,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ],
            );
          },
          loading: () => const LoadingSkeleton(height: 80),
          error: (e, _) => Text('Unable to load records: $e'),
        ),
      ],
    );
  }
}

class _AddAppointmentDialog extends ConsumerStatefulWidget {
  const _AddAppointmentDialog();

  @override
  ConsumerState<_AddAppointmentDialog> createState() =>
      _AddAppointmentDialogState();
}

class _AddAppointmentDialogState extends ConsumerState<_AddAppointmentDialog> {
  final _titleController = TextEditingController();
  final _providerController = TextEditingController();
  DateTime _date = dateOnly(DateTime.now().add(const Duration(days: 7)));

  @override
  void dispose() {
    _titleController.dispose();
    _providerController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return CustomDialog(
      title: 'Add appointment',
      icon: LifeOsIcons.appointment,
      maxWidth: 420,
      actions: [
        SecondaryButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        PrimaryButton(
          color: LifeOsTokens.accentHealth,
          foregroundColor: LifeOsTokens.bgPrimary,
          onPressed: () async {
            if (_titleController.text.trim().isEmpty) return;
            await ref.read(healthRepositoryProvider).addAppointment(
                  id: ref.read(idGeneratorProvider).nextId(),
                  title: _titleController.text,
                  provider: _providerController.text,
                  scheduledAt: _date,
                  now: ref.read(clockProvider).nowUtc(),
                );
            if (context.mounted) Navigator.of(context).pop();
          },
          child: const Text('Save'),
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
          TextField(
            controller: _providerController,
            decoration: const InputDecoration(
              labelText: 'Doctor / provider (optional)',
            ),
          ),
          const SizedBox(height: LifeOsTokens.spaceMdSm),
          Row(
            children: [
              Expanded(child: Text('Date: ${formatDateKey(_date)}')),
              GhostButton(
                color: LifeOsTokens.accentHealth,
                onPressed: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: _date,
                    firstDate: DateTime(2020),
                    lastDate: DateTime(2100),
                  );
                  if (picked != null && mounted) {
                    setState(() => _date = dateOnly(picked));
                  }
                },
                child: const Text('Change'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AddMedicationDialog extends ConsumerStatefulWidget {
  const _AddMedicationDialog();

  @override
  ConsumerState<_AddMedicationDialog> createState() =>
      _AddMedicationDialogState();
}

class _AddMedicationDialogState extends ConsumerState<_AddMedicationDialog> {
  final _nameController = TextEditingController();
  final _dosageController = TextEditingController();
  final _scheduleController = TextEditingController();
  bool _reminder = false;

  @override
  void dispose() {
    _nameController.dispose();
    _dosageController.dispose();
    _scheduleController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return CustomDialog(
      title: 'Add medication',
      icon: LifeOsIcons.medication,
      maxWidth: 420,
      actions: [
        SecondaryButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        PrimaryButton(
          color: LifeOsTokens.accentHealth,
          foregroundColor: LifeOsTokens.bgPrimary,
          onPressed: () async {
            if (_nameController.text.trim().isEmpty) return;
            await ref.read(healthRepositoryProvider).addMedication(
                  id: ref.read(idGeneratorProvider).nextId(),
                  name: _nameController.text,
                  dosage: _dosageController.text,
                  schedule: _scheduleController.text,
                  reminderEnabled: _reminder,
                  now: ref.read(clockProvider).nowUtc(),
                );
            if (context.mounted) Navigator.of(context).pop();
          },
          child: const Text('Save'),
        ),
      ],
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _nameController,
            autofocus: true,
            decoration: const InputDecoration(labelText: 'Medication name'),
          ),
          const SizedBox(height: LifeOsTokens.spaceMd),
          TextField(
            controller: _dosageController,
            decoration: const InputDecoration(labelText: 'Dosage (optional)'),
          ),
          const SizedBox(height: LifeOsTokens.spaceMd),
          TextField(
            controller: _scheduleController,
            decoration: const InputDecoration(
              labelText: 'Schedule (e.g. 08:00, 20:00)',
            ),
          ),
          SwitchListTile(
            contentPadding: EdgeInsetsDirectional.zero,
            title: const Text('Reminder preference'),
            value: _reminder,
            onChanged: (value) => setState(() => _reminder = value),
          ),
        ],
      ),
    );
  }
}

class _AddHealthTaskDialog extends ConsumerStatefulWidget {
  const _AddHealthTaskDialog();

  @override
  ConsumerState<_AddHealthTaskDialog> createState() =>
      _AddHealthTaskDialogState();
}

class _AddHealthTaskDialogState extends ConsumerState<_AddHealthTaskDialog> {
  final _titleController = TextEditingController();

  @override
  void dispose() {
    _titleController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return CustomDialog(
      title: 'Add health task',
      icon: LifeOsIcons.healthTask,
      maxWidth: 400,
      actions: [
        SecondaryButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        PrimaryButton(
          color: LifeOsTokens.accentHealth,
          foregroundColor: LifeOsTokens.bgPrimary,
          onPressed: () async {
            if (_titleController.text.trim().isEmpty) return;
            await ref.read(healthRepositoryProvider).addTask(
                  id: ref.read(idGeneratorProvider).nextId(),
                  title: _titleController.text,
                  now: ref.read(clockProvider).nowUtc(),
                );
            if (context.mounted) Navigator.of(context).pop();
          },
          child: const Text('Save'),
        ),
      ],
      child: TextField(
        controller: _titleController,
        autofocus: true,
        decoration: const InputDecoration(labelText: 'Task'),
      ),
    );
  }
}

class _AddRecordDialog extends ConsumerStatefulWidget {
  const _AddRecordDialog();

  @override
  ConsumerState<_AddRecordDialog> createState() => _AddRecordDialogState();
}

class _AddRecordDialogState extends ConsumerState<_AddRecordDialog> {
  final _titleController = TextEditingController();
  final _detailsController = TextEditingController();
  String _category = 'note';

  @override
  void dispose() {
    _titleController.dispose();
    _detailsController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return CustomDialog(
      title: 'Add health record',
      icon: LifeOsIcons.healthRecord,
      maxWidth: 440,
      actions: [
        SecondaryButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        PrimaryButton(
          color: LifeOsTokens.accentHealth,
          foregroundColor: LifeOsTokens.bgPrimary,
          onPressed: () async {
            if (_titleController.text.trim().isEmpty) return;
            final now = ref.read(clockProvider).nowUtc();
            await ref.read(healthRepositoryProvider).addRecord(
                  id: ref.read(idGeneratorProvider).nextId(),
                  recordDate: formatDateKey(now.toLocal()),
                  category: _category,
                  title: _titleController.text,
                  details: _detailsController.text,
                  now: now,
                );
            if (context.mounted) Navigator.of(context).pop();
          },
          child: const Text('Save'),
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
          DropdownButtonFormField<String>(
            initialValue: _category,
            decoration: const InputDecoration(labelText: 'Category'),
            items: const [
              DropdownMenuItem(value: 'note', child: Text('Note')),
              DropdownMenuItem(value: 'lab', child: Text('Lab result')),
              DropdownMenuItem(value: 'symptom', child: Text('Symptom')),
              DropdownMenuItem(
                value: 'measurement',
                child: Text('Measurement'),
              ),
              DropdownMenuItem(value: 'document', child: Text('Document')),
            ],
            onChanged: (value) {
              if (value != null) setState(() => _category = value);
            },
          ),
          const SizedBox(height: LifeOsTokens.spaceMd),
          TextField(
            controller: _detailsController,
            maxLines: 3,
            decoration: const InputDecoration(labelText: 'Private details'),
          ),
        ],
      ),
    );
  }
}
