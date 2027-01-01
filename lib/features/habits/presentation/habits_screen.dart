import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/services/core_providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/date_key.dart';
import '../../../core/widgets/lifeos_widgets.dart';
import '../../goals/data/goals_providers.dart';
import '../../goals/domain/entities/strategic_goal.dart';
import '../data/habits_providers.dart';
import '../domain/habit_item.dart';
import 'widgets/habit_contribution_grid.dart';

class HabitsScreen extends ConsumerWidget {
  const HabitsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final surfaces = LifeOsSurfaceColors.of(context);
    final habitsAsync = ref.watch(habitsStreamProvider);
    final logs = ref.watch(yearlyHabitLogsProvider).value ?? const [];
    final goals = ref.watch(goalsStreamProvider).value ?? const [];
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
              assetPath: 'assets/images/habits_banner.jpg',
              overline: 'Consistency · Routines',
              title: 'Habits',
              subtitle:
                  'Calm daily consistency — adjustable without altering strategic goals.',
              accentColor: surfaces.success,
              actions: PrimaryButton(
                onPressed: () =>
                    showCreateOrEditHabitDialog(context, goals: goals),
                icon: LifeOsIcons.add,
                child: const Text('New habit'),
              ),
            ),
            const SizedBox(height: LifeOsTokens.spaceLg),
            habitsAsync.when(
              data: (habits) {
                if (habits.isEmpty) {
                  return ElevatedCard(
                    padding:
                        const EdgeInsetsDirectional.all(LifeOsTokens.spaceXl),
                    child: EmptyState(
                      icon: LifeOsIcons.habits,
                      iconColor: surfaces.success,
                      title: 'Steady daily rhythms',
                      subtitle:
                          'Track recurring routines calmly over time without punitive streaks or loud gamification.',
                      actionLabel: 'Create first habit',
                      onAction: () =>
                          showCreateOrEditHabitDialog(context, goals: goals),
                    ),
                  );
                }

                final last7Days = List<DateTime>.generate(
                  7,
                  (i) => today.subtract(Duration(days: 6 - i)),
                  growable: false,
                );
                final last30Keys = <String>{
                  for (var i = 0; i < 30; i++)
                    formatDateKey(today.subtract(Duration(days: i))),
                };

                return Column(
                  children: [
                    for (int i = 0; i < habits.length; i++) ...[
                      if (i > 0) const SizedBox(height: LifeOsTokens.spaceMd),
                      _HabitConsistencyCard(
                        habit: habits[i],
                        goals: goals,
                        today: today,
                        last7Days: last7Days,
                        completedDateKeys: logs
                            .where(
                              (l) => l.habitId == habits[i].id && l.completed,
                            )
                            .map((l) => l.dateKey)
                            .toSet(),
                        last30Keys: last30Keys,
                      ),
                    ],
                  ],
                );
              },
              loading: () => const Column(
                children: [
                  LoadingSkeleton(height: 120),
                  SizedBox(height: LifeOsTokens.spaceMd),
                  LoadingSkeleton(height: 120),
                ],
              ),
              error: (e, _) => Text('Unable to load habits: $e'),
            ),
          ],
        ),
      ),
    );
  }
}

class _HabitConsistencyCard extends ConsumerWidget {
  const _HabitConsistencyCard({
    required this.habit,
    required this.goals,
    required this.today,
    required this.last7Days,
    required this.completedDateKeys,
    required this.last30Keys,
  });

  final HabitItem habit;
  final List<StrategicGoal> goals;
  final DateTime today;
  final List<DateTime> last7Days;
  final Set<String> completedDateKeys;
  final Set<String> last30Keys;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final surfaces = LifeOsSurfaceColors.of(context);
    final todayKey = formatDateKey(today);
    final doneToday = completedDateKeys.contains(todayKey);
    final daysIn30 = completedDateKeys.intersection(last30Keys).length;
    final ratio = (daysIn30 / 30).clamp(0.0, 1.0);

    return ElevatedCard(
      borderColor: doneToday
          ? surfaces.success.withValues(alpha: 0.35)
          : surfaces.subtleBorder,
      padding: const EdgeInsetsDirectional.all(LifeOsTokens.cardContentPadding),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              LifeOsIconButton(
                icon: doneToday ? LifeOsIcons.check : LifeOsIcons.circle,
                tooltip: doneToday ? 'Mark incomplete' : 'Mark complete today',
                size: 36,
                iconSize: 16,
                color: doneToday ? surfaces.success : surfaces.textMuted,
                backgroundColor: doneToday
                    ? surfaces.success.withValues(alpha: 0.14)
                    : surfaces.cardElevated,
                borderColor: doneToday
                    ? surfaces.success.withValues(alpha: 0.45)
                    : surfaces.softBorder,
                onPressed: () async {
                  await ref.read(habitsRepositoryProvider).setHabitCompletion(
                        logId: ref.read(idGeneratorProvider).nextId(),
                        habitId: habit.id,
                        dateLocal: today,
                        completed: !doneToday,
                        now: ref.read(clockProvider).nowUtc(),
                      );
                },
              ),
              const SizedBox(width: LifeOsTokens.spaceMdSm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(habit.name, style: theme.textTheme.titleMedium),
                    Text(
                      '${habit.cadence.label} · $daysIn30 of last 30 days'
                      '${habit.isActive ? '' : ' · Paused'}',
                      style: LifeOsTokens.caption(color: surfaces.textMuted),
                    ),
                  ],
                ),
              ),
              PopupMenuButton<String>(
                tooltip: 'Habit actions',
                icon: Icon(
                  LifeOsIcons.more,
                  size: 16,
                  color: surfaces.textMuted,
                ),
                onSelected: (action) async {
                  if (action == 'edit') {
                    await showCreateOrEditHabitDialog(
                      context,
                      goals: goals,
                      existing: habit,
                    );
                  } else if (action == 'delete') {
                    await ref.read(habitsRepositoryProvider).softDeleteHabit(
                          id: habit.id,
                          now: ref.read(clockProvider).nowUtc(),
                        );
                  }
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'edit', child: Text('Edit')),
                  PopupMenuItem(value: 'delete', child: Text('Delete')),
                ],
              ),
            ],
          ),
          if (habit.description.isNotEmpty) ...[
            const SizedBox(height: LifeOsTokens.spaceSm),
            Text(habit.description, style: theme.textTheme.bodySmall),
          ],
          const SizedBox(height: LifeOsTokens.spaceMd),
          ProgressBar(
            value: ratio,
            height: 5,
            color: doneToday ? surfaces.success : surfaces.accentPrimary,
            label: '30-day consistency',
            showPercentage: true,
          ),
          const SizedBox(height: LifeOsTokens.spaceMd),
          Row(
            children: [
              for (final day in last7Days)
                Expanded(
                  child: _DayCheckCell(
                    day: day,
                    completed: completedDateKeys.contains(formatDateKey(day)),
                    isToday: formatDateKey(day) == todayKey,
                    onTap: () async {
                      final key = formatDateKey(day);
                      await ref
                          .read(habitsRepositoryProvider)
                          .setHabitCompletion(
                            logId: ref.read(idGeneratorProvider).nextId(),
                            habitId: habit.id,
                            dateLocal: day,
                            completed: !completedDateKeys.contains(key),
                            now: ref.read(clockProvider).nowUtc(),
                          );
                    },
                  ),
                ),
            ],
          ),
          const SizedBox(height: LifeOsTokens.spaceMd),
          HabitContributionGrid(
            today: today,
            completedDateKeys: completedDateKeys,
            onToggleDay: (day) async {
              final key = formatDateKey(day);
              await ref.read(habitsRepositoryProvider).setHabitCompletion(
                    logId: ref.read(idGeneratorProvider).nextId(),
                    habitId: habit.id,
                    dateLocal: day,
                    completed: !completedDateKeys.contains(key),
                    now: ref.read(clockProvider).nowUtc(),
                  );
            },
          ),
        ],
      ),
    );
  }
}

class _DayCheckCell extends StatelessWidget {
  const _DayCheckCell({
    required this.day,
    required this.completed,
    required this.isToday,
    required this.onTap,
  });

  final DateTime day;
  final bool completed;
  final bool isToday;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final surfaces = LifeOsSurfaceColors.of(context);
    return InkWell(
      borderRadius: LifeOsTokens.borderRadius(LifeOsTokens.radiusSm),
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 2),
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: completed
              ? surfaces.success.withValues(alpha: 0.14)
              : surfaces.cardElevated.withValues(alpha: 0.55),
          borderRadius: LifeOsTokens.borderRadius(LifeOsTokens.radiusSm),
          border: Border.all(
            color: isToday
                ? surfaces.accentPrimary.withValues(alpha: 0.55)
                : (completed
                    ? surfaces.success.withValues(alpha: 0.35)
                    : surfaces.subtleBorder),
            width: 1,
          ),
        ),
        child: Column(
          children: [
            Text(
              DateFormat('E').format(day).substring(0, 1),
              style: LifeOsTokens.caption(
                color: isToday ? surfaces.accentPrimary : surfaces.textMuted,
                size: 10,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '${day.day}',
              style: LifeOsTokens.numeric(
                color: completed
                    ? surfaces.success
                    : Theme.of(context).colorScheme.onSurfaceVariant,
                size: 12.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Future<void> showCreateOrEditHabitDialog(
  BuildContext context, {
  required List<StrategicGoal> goals,
  HabitItem? existing,
}) {
  return showDialog<void>(
    context: context,
    builder: (_) => _HabitDialog(goals: goals, existing: existing),
  );
}

class _HabitDialog extends ConsumerStatefulWidget {
  const _HabitDialog({required this.goals, this.existing});

  final List<StrategicGoal> goals;
  final HabitItem? existing;

  @override
  ConsumerState<_HabitDialog> createState() => _HabitDialogState();
}

class _HabitDialogState extends ConsumerState<_HabitDialog> {
  late final TextEditingController _nameController;
  late final TextEditingController _descController;
  late HabitCadence _cadence;
  late String? _goalId;
  late bool _isActive;
  String? _error;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _nameController = TextEditingController(text: e?.name ?? '');
    _descController = TextEditingController(text: e?.description ?? '');
    _cadence = e?.cadence ?? HabitCadence.daily;
    _goalId = e?.goalId;
    _isActive = e?.isActive ?? true;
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
      title: existing == null ? 'New habit' : 'Edit habit',
      subtitle: 'Build calm, sustainable daily routines.',
      icon: LifeOsIcons.habits,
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
            final repo = ref.read(habitsRepositoryProvider);
            final now = ref.read(clockProvider).nowUtc();
            if (existing == null) {
              await repo.createHabit(
                id: ref.read(idGeneratorProvider).nextId(),
                name: name,
                description: _descController.text,
                goalId: _goalId,
                cadence: _cadence,
                now: now,
              );
            } else {
              await repo.updateHabit(
                id: existing.id,
                name: name,
                description: _descController.text,
                goalId: _goalId,
                lifeAreaId: existing.lifeAreaId,
                cadence: _cadence,
                targetPerPeriod: existing.targetPerPeriod,
                isActive: _isActive,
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
              labelText: 'Habit name',
              hintText: 'e.g. German reading (20 min)',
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
          const SizedBox(height: LifeOsTokens.spaceMd),
          DropdownButtonFormField<HabitCadence>(
            initialValue: _cadence,
            decoration: const InputDecoration(labelText: 'Cadence'),
            items: [
              for (final c in HabitCadence.values)
                DropdownMenuItem(value: c, child: Text(c.label)),
            ],
            onChanged: (value) {
              if (value != null) setState(() => _cadence = value);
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
          if (existing != null) ...[
            const SizedBox(height: LifeOsTokens.spaceSm),
            SwitchListTile(
              contentPadding: EdgeInsetsDirectional.zero,
              title: const Text('Active'),
              value: _isActive,
              onChanged: (value) => setState(() => _isActive = value),
            ),
          ],
          if (_error != null) ...[
            const SizedBox(height: LifeOsTokens.spaceSm),
            Text(_error!, style: LifeOsTokens.bodySmall(color: surfaces.error)),
          ],
        ],
      ),
    );
  }
}
