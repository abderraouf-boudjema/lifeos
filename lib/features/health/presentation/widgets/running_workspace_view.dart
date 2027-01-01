import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../core/database/app_database.dart';
import '../../../../core/services/core_providers.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/lifeos_widgets.dart';
import '../../data/fitness_running_repository.dart';
import '../../domain/running_math.dart';
import '../../domain/training_plan_generator.dart';
import 'running_tracker_dialog.dart';

class RunningWorkspaceView extends ConsumerStatefulWidget {
  const RunningWorkspaceView({super.key});

  @override
  ConsumerState<RunningWorkspaceView> createState() =>
      _RunningWorkspaceViewState();
}

class _RunningWorkspaceViewState extends ConsumerState<RunningWorkspaceView> {
  int _subTab = 0; // 0=Dashboard, 1=Plans, 2=Calendar, 3=Analytics/PRs, 4=Routes/Journal
  String _range = '30d';
  bool _useMiles = false;
  String _journalQuery = '';

  DateTime? _cutoffForRange(DateTime now) {
    return switch (_range) {
      '7d' => now.subtract(const Duration(days: 7)),
      '30d' => now.subtract(const Duration(days: 30)),
      '90d' => now.subtract(const Duration(days: 90)),
      '6m' => now.subtract(const Duration(days: 180)),
      '1y' => now.subtract(const Duration(days: 365)),
      _ => null,
    };
  }

  Future<void> _openPlanGeneratorDialog() async {
    final nameCtrl = TextEditingController(text: 'Endurance Foundation');
    final weeklyKmCtrl = TextEditingController(text: '12');
    final longestCtrl = TextEditingController(text: '5');
    RunningGoalType goal = RunningGoalType.run10k;
    int daysPerWeek = 3;
    bool hasInjury = false;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: const Text('Generate Training Plan'),
          content: SizedBox(
            width: 480,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(labelText: 'Plan Name'),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<RunningGoalType>(
                    initialValue: goal,
                    decoration: const InputDecoration(labelText: 'Training Goal'),
                    items: [
                      for (final g in RunningGoalType.values)
                        DropdownMenuItem(value: g, child: Text(g.label)),
                    ],
                    onChanged: (v) =>
                        setS(() => goal = v ?? RunningGoalType.run10k),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: weeklyKmCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Current Weekly km',
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: longestCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Recent Longest Run km',
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(child: Text('Training Days / Week: $daysPerWeek')),
                      Expanded(
                        child: Slider(
                          value: daysPerWeek.toDouble(),
                          min: 2,
                          max: 6,
                          divisions: 4,
                          onChanged: (v) =>
                              setS(() => daysPerWeek = v.round()),
                        ),
                      ),
                    ],
                  ),
                  CheckboxListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    value: hasInjury,
                    onChanged: (v) => setS(() => hasInjury = v ?? false),
                    title: const Text(
                      'Recent injury history (starts with Initial Assessment)',
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            GhostButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            PrimaryButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Generate Plan'),
            ),
          ],
        ),
      ),
    );

    if (ok == true && nameCtrl.text.trim().isNotEmpty) {
      final now = ref.read(clockProvider).nowUtc();
      await ref.read(fitnessRunningRepositoryProvider).createGeneratedPlan(
            name: nameCtrl.text,
            goalType: goal,
            baselineWeeklyKm: double.tryParse(weeklyKmCtrl.text) ?? 8.0,
            baselineLongestRunKm: double.tryParse(longestCtrl.text) ?? 4.0,
            weeklyDays: daysPerWeek,
            maxSessionMinutes: 90,
            startDate: now.toLocal(),
            hasInjuryHistory: hasInjury,
            nowUtc: now,
          );
    }
    nameCtrl.dispose();
    weeklyKmCtrl.dispose();
    longestCtrl.dispose();
  }

  Future<void> _importGpxDialog() async {
    final ctrl = TextEditingController();
    String? err;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: const Text('Import GPX Route'),
          content: SizedBox(
            width: 500,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: ctrl,
                  maxLines: 7,
                  decoration: const InputDecoration(
                    labelText: 'Paste GPX XML content (<gpx>...)',
                  ),
                ),
                if (err != null) ...[
                  const SizedBox(height: 8),
                  Text(err!, style: const TextStyle(color: LifeOsTokens.error)),
                ],
              ],
            ),
          ),
          actions: [
            GhostButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            PrimaryButton(
              onPressed: () async {
                try {
                  final parsed = GpxCodec.parseGpx(ctrl.text);
                  final filtered = RunningMath.filterGpsPoints(parsed.points);
                  await ref.read(fitnessRunningRepositoryProvider).saveRoute(
                        name: parsed.name,
                        points: filtered,
                        nowUtc: ref.read(clockProvider).nowUtc(),
                      );
                  if (ctx.mounted) Navigator.of(ctx).pop();
                } catch (e) {
                  setS(() => err = '$e');
                }
              },
              child: const Text('Import Route'),
            ),
          ],
        ),
      ),
    );
    ctrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final surfaces = LifeOsSurfaceColors.of(context);
    final runs = ref.watch(runsStreamProvider).value ?? const [];
    final prs = ref.watch(personalRecordsStreamProvider).value ?? const [];
    final plans = ref.watch(trainingPlansStreamProvider).value ?? const [];
    final workouts =
        ref.watch(allPlannedWorkoutsStreamProvider).value ?? const [];
    final routes = ref.watch(runningRoutesStreamProvider).value ?? const [];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 16, 8),
          child: Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              for (final (idx, label) in const [
                (0, 'Dashboard'),
                (1, 'Training Plans'),
                (2, 'Calendar'),
                (3, 'Analytics & PRs'),
                (4, 'Routes & Journal'),
              ])
                ChoiceChip(
                  label: Text(label),
                  selected: _subTab == idx,
                  onSelected: (_) => setState(() => _subTab = idx),
                ),
              const SizedBox(width: 8),
              FilterChip(
                label: Text(_useMiles ? 'Units: Miles' : 'Units: km'),
                selected: _useMiles,
                onSelected: (v) => setState(() => _useMiles = v),
              ),
              PrimaryButton(
                onPressed: () =>
                    showRunTrackerFlow(context, useMiles: _useMiles),
                icon: LifeOsIcons.timer,
                child: const Text('Start Run'),
              ),
            ],
          ),
        ),
        Expanded(
          child: switch (_subTab) {
            0 => _buildDashboard(context, surfaces, runs, plans, workouts, prs),
            1 => _buildPlans(context, surfaces, plans, workouts),
            2 => _buildCalendar(context, surfaces, workouts),
            3 => _buildAnalyticsAndPrs(context, surfaces, runs, prs),
            _ => _buildRoutesAndJournal(context, surfaces, routes, runs),
          },
        ),
      ],
    );
  }

  Widget _buildDashboard(
    BuildContext context,
    LifeOsSurfaceColors surfaces,
    List<RunWithDetails> runs,
    List<TrainingPlanRow> plans,
    List<PlannedWorkoutRow> workouts,
    List<PersonalRecordRow> prs,
  ) {
    final now = ref.watch(clockProvider).nowUtc();
    final cutoff = _cutoffForRange(now);
    final rangedRuns = cutoff == null
        ? runs
        : runs.where((r) => r.activity.startedAt.isAfter(cutoff)).toList();

    final weekAgo = now.subtract(const Duration(days: 7));
    final weeklyDistM = runs
        .where((r) => r.activity.startedAt.isAfter(weekAgo))
        .fold<double>(0.0, (s, r) => s + r.run.distanceMeters);
    final totalDistM = rangedRuns.fold<double>(
      0.0,
      (s, r) => s + r.run.distanceMeters,
    );
    final totalSec = rangedRuns.fold<int>(
      0,
      (s, r) => s + r.activity.durationSeconds,
    );
    final longestM = rangedRuns.fold<double>(
      0.0,
      (m, r) => r.run.distanceMeters > m ? r.run.distanceMeters : m,
    );
    final totalEle = rangedRuns.fold<double>(
      0.0,
      (s, r) => s + r.run.elevationGainMeters,
    );
    final avgPace = RunningMath.paceSecPerKm(totalDistM, totalSec);

    final activePlan = plans.where((p) => p.status == 'active').firstOrNull;
    final nextWorkout = workouts
        .where((w) => w.status == 'planned' && w.sessionType != 'rest')
        .firstOrNull;

    return ListView(
      padding: const EdgeInsetsDirectional.all(LifeOsTokens.spaceLg),
      children: [
        ElevatedCard(
          borderColor: LifeOsTokens.highlightCyan.withValues(alpha: 0.35),
          padding: const EdgeInsetsDirectional.all(20),
          child: Wrap(
            spacing: 16,
            runSpacing: 12,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    activePlan == null
                        ? 'ATHLETIC COMMAND CENTER'
                        : '${activePlan.name.toUpperCase()} · ${TrainingPhaseType.fromDb(activePlan.currentPhase).label.toUpperCase()}',
                    style: LifeOsTokens.sectionOverline(
                      color: LifeOsTokens.highlightCyan,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    nextWorkout != null
                        ? 'Next: ${nextWorkout.title} (${nextWorkout.scheduledDate})'
                        : 'Ready for your next session',
                    style: LifeOsTokens.displayLarge(
                      color: Theme.of(context).colorScheme.onSurface,
                      size: 20,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '7-day volume: ${RunningMath.formatDistance(weeklyDistM, useMiles: _useMiles)} · ${prs.length} PRs tracked',
                    style: LifeOsTokens.bodySmall(color: surfaces.textMuted),
                  ),
                ],
              ),
              PrimaryButton(
                onPressed: () => showRunTrackerFlow(
                  context,
                  plannedWorkout: nextWorkout,
                  useMiles: _useMiles,
                ),
                icon: LifeOsIcons.timer,
                child: Text(
                  nextWorkout != null ? 'Start Scheduled Run' : 'Start Run',
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final r in const ['7d', '30d', '90d', '6m', '1y', 'all']) ...[
                ChoiceChip(
                  label: Text(r.toUpperCase()),
                  selected: _range == r,
                  onSelected: (_) => setState(() => _range = r),
                ),
                const SizedBox(width: 6),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (rangedRuns.isEmpty)
          ElevatedCard(
            padding: const EdgeInsetsDirectional.all(LifeOsTokens.spaceXl),
            child: EmptyState(
              icon: LifeOsIcons.activity,
              title: 'No runs recorded in this window',
              subtitle:
                  'Start a live run, log a manual run, or generate a baseline training plan.',
              actionLabel: 'Start First Run',
              onAction: () => showRunTrackerFlow(context, useMiles: _useMiles),
            ),
          )
        else ...[
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              _RunStatBox(
                label: 'Distance',
                value: RunningMath.formatDistance(
                  totalDistM,
                  useMiles: _useMiles,
                ),
              ),
              _RunStatBox(label: 'Runs', value: '${rangedRuns.length}'),
              _RunStatBox(
                label: 'Total Time',
                value: RunningMath.formatDuration(totalSec),
              ),
              _RunStatBox(
                label: 'Avg Pace',
                value: RunningMath.formatPace(avgPace, useMiles: _useMiles),
              ),
              _RunStatBox(
                label: 'Longest Run',
                value: RunningMath.formatDistance(
                  longestM,
                  useMiles: _useMiles,
                ),
              ),
              _RunStatBox(
                label: 'Elevation Gain',
                value: '${totalEle.toStringAsFixed(0)} m',
              ),
            ],
          ),
          const SizedBox(height: 14),
          DashboardCard(
            title: 'Recent Runs',
            subtitle: 'Actual recorded activities',
            icon: LifeOsIcons.history,
            iconColor: LifeOsTokens.highlightCyan,
            child: Column(
              children: [
                for (final item in rangedRuns.take(8))
                  ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(item.activity.title),
                    subtitle: Text(
                      '${DateFormat.yMMMd().format(item.activity.startedAt.toLocal())} · '
                      '${item.run.runType.toUpperCase()} · RPE ${item.activity.rpe}/10',
                    ),
                    trailing: Text(
                      '${RunningMath.formatDistance(item.run.distanceMeters, useMiles: _useMiles)} · '
                      '${RunningMath.formatPace(item.run.avgPaceSecPerKm, useMiles: _useMiles)}',
                      style: LifeOsTokens.numeric(
                        color: LifeOsTokens.highlightCyan,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildPlans(
    BuildContext context,
    LifeOsSurfaceColors surfaces,
    List<TrainingPlanRow> plans,
    List<PlannedWorkoutRow> workouts,
  ) {
    return ListView(
      padding: const EdgeInsetsDirectional.all(LifeOsTokens.spaceLg),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Training Plans',
              style: LifeOsTokens.heading2(
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
            PrimaryButton(
              onPressed: _openPlanGeneratorDialog,
              icon: LifeOsIcons.add,
              child: const Text('Generate Plan'),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (plans.isEmpty)
          ElevatedCard(
            padding: const EdgeInsetsDirectional.all(LifeOsTokens.spaceXl),
            child: EmptyState(
              icon: LifeOsIcons.compass,
              title: 'No training plan yet',
              subtitle:
                  'Generate a structured plan grounded in your current weekly mileage and target goal.',
              actionLabel: 'Generate Plan',
              onAction: _openPlanGeneratorDialog,
            ),
          )
        else
          for (final p in plans) ...[
            ElevatedCard(
              padding: const EdgeInsetsDirectional.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      StatusBadge(
                        label: RunningGoalType.fromDb(p.goalType).label,
                        color: LifeOsTokens.primary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          p.name,
                          style: LifeOsTokens.heading3(
                            color: Theme.of(context).colorScheme.onSurface,
                          ),
                        ),
                      ),
                      Text(
                        '${p.weeklyDays}d/wk · Base ${p.baselineWeeklyKm} km/wk',
                        style: LifeOsTokens.caption(color: surfaces.textMuted),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  for (final w in workouts
                      .where((wk) => wk.planId == p.id)
                      .take(7))
                    ExpansionTile(
                      dense: true,
                      tilePadding: EdgeInsets.zero,
                      title: Text(
                        '${w.scheduledDate} · ${w.title}',
                        style: LifeOsTokens.bodySmall(
                          color: Theme.of(context).colorScheme.onSurface,
                        ),
                      ),
                      subtitle: Text(
                        'Wk ${w.weekNumber} · ${w.targetIntensity} · ${w.estimatedDistanceKm} km · ${w.status}',
                        style: LifeOsTokens.caption(color: surfaces.textMuted),
                      ),
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Objective: ${w.objective}'),
                              Text('Warm-up: ${w.warmup}'),
                              Text('Main set: ${w.mainSet}'),
                              Text('Cool-down: ${w.cooldown}'),
                              Text('Recovery: ${w.recoveryGuidance}'),
                            ],
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
      ],
    );
  }

  Widget _buildCalendar(
    BuildContext context,
    LifeOsSurfaceColors surfaces,
    List<PlannedWorkoutRow> workouts,
  ) {
    return ListView(
      padding: const EdgeInsetsDirectional.all(LifeOsTokens.spaceLg),
      children: [
        Text(
          'Training Calendar',
          style: LifeOsTokens.heading2(
            color: Theme.of(context).colorScheme.onSurface,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Missed workouts never auto-shift recovery days. Reschedule intentionally.',
          style: LifeOsTokens.bodySmall(color: surfaces.textMuted),
        ),
        const SizedBox(height: 12),
        if (workouts.isEmpty)
          const EmptyState(
            icon: LifeOsIcons.calendar,
            title: 'No scheduled workouts',
            subtitle: 'Generate a training plan to populate your calendar.',
          )
        else
          for (final w in workouts.take(28))
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: ElevatedCard(
                padding: const EdgeInsetsDirectional.all(12),
                child: Row(
                  children: [
                    StatusBadge(
                      label: w.sessionType.toUpperCase(),
                      color: w.sessionType == 'rest'
                          ? surfaces.textMuted
                          : LifeOsTokens.highlightCyan,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${w.scheduledDate} · ${w.title}',
                            style: LifeOsTokens.label(
                              color: Theme.of(context).colorScheme.onSurface,
                            ),
                          ),
                          Text(
                            '${w.estimatedDistanceKm} km · ${w.estimatedDurationMinutes}m · ${w.status}',
                            style: LifeOsTokens.caption(
                              color: surfaces.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (w.status == 'planned' && w.sessionType != 'rest')
                      SecondaryButton(
                        onPressed: () async {
                          final picked = await showDatePicker(
                            context: context,
                            initialDate: DateTime.tryParse(w.scheduledDate) ??
                                DateTime.now(),
                            firstDate: DateTime(2025),
                            lastDate: DateTime(2030),
                          );
                          if (picked != null) {
                            final str =
                                '${picked.year.toString().padLeft(4, '0')}-'
                                '${picked.month.toString().padLeft(2, '0')}-'
                                '${picked.day.toString().padLeft(2, '0')}';
                            await ref
                                .read(fitnessRunningRepositoryProvider)
                                .rescheduleWorkout(
                                  workoutId: w.id,
                                  newDate: str,
                                  nowUtc: ref.read(clockProvider).nowUtc(),
                                );
                          }
                        },
                        child: const Text('Reschedule'),
                      ),
                  ],
                ),
              ),
            ),
      ],
    );
  }

  Widget _buildAnalyticsAndPrs(
    BuildContext context,
    LifeOsSurfaceColors surfaces,
    List<RunWithDetails> runs,
    List<PersonalRecordRow> prs,
  ) {
    // Find best qualifying run >= 3km for optional Riegel race prediction.
    final refRun = runs
        .where((r) => r.run.distanceMeters >= 3000 && r.activity.durationSeconds > 0)
        .firstOrNull;

    return ListView(
      padding: const EdgeInsetsDirectional.all(LifeOsTokens.spaceLg),
      children: [
        DashboardCard(
          title: 'Personal Records',
          subtitle: 'Registered strictly from qualifying activity data',
          icon: LifeOsIcons.star,
          iconColor: LifeOsTokens.warning,
          child: prs.isEmpty
              ? Text(
                  'No personal records yet. Complete a run of 400m or more.',
                  style: LifeOsTokens.bodySmall(color: surfaces.textMuted),
                )
              : Column(
                  children: [
                    for (final pr in prs)
                      ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text(pr.distanceKey.toUpperCase()),
                        subtitle: Text(
                          '${pr.recordType.replaceAll('_', ' ')} · '
                          '${DateFormat.yMMMd().format(pr.achievedAt.toLocal())}',
                        ),
                        trailing: Text(
                          '${RunningMath.formatDuration(pr.timeSeconds)} '
                          '(${RunningMath.formatPace(pr.paceSecPerKm, useMiles: _useMiles)})',
                          style: LifeOsTokens.numeric(
                            color: LifeOsTokens.warning,
                          ),
                        ),
                      ),
                  ],
                ),
        ),
        const SizedBox(height: 14),
        DashboardCard(
          title: 'Race Performance Estimates (Riegel)',
          subtitle:
              'Estimates only — not guarantees. Requires at least one recorded run ≥ 3 km.',
          icon: LifeOsIcons.trendingUp,
          iconColor: LifeOsTokens.highlightCyan,
          child: refRun == null
              ? Text(
                  'Insufficient data: record at least one run ≥ 3 km to unlock estimates.',
                  style: LifeOsTokens.bodySmall(color: surfaces.textMuted),
                )
              : Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    for (final target in const [
                      ('5K', 5000.0),
                      ('10K', 10000.0),
                      ('Half Marathon', 21097.5),
                      ('Marathon', 42195.0),
                    ])
                      _RunStatBox(
                        label: '${target.$1} (Est.)',
                        value: RunningMath.formatDuration(
                          RunningMath.estimateRaceTimeSeconds(
                                referenceDistanceMeters:
                                    refRun.run.distanceMeters,
                                referenceTimeSeconds:
                                    refRun.activity.durationSeconds,
                                targetDistanceMeters: target.$2,
                              ) ??
                              0,
                        ),
                      ),
                  ],
                ),
        ),
      ],
    );
  }

  Widget _buildRoutesAndJournal(
    BuildContext context,
    LifeOsSurfaceColors surfaces,
    List<RunningRouteRow> routes,
    List<RunWithDetails> runs,
  ) {
    final filteredRuns = runs.where((r) {
      if (_journalQuery.isEmpty) return true;
      final q = _journalQuery.toLowerCase();
      return r.activity.title.toLowerCase().contains(q) ||
          r.activity.notes.toLowerCase().contains(q) ||
          r.run.terrain.toLowerCase().contains(q);
    }).toList();

    return ListView(
      padding: const EdgeInsetsDirectional.all(LifeOsTokens.spaceLg),
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: WrapAlignment.spaceBetween,
          children: [
            Text(
              'Routes & Running Journal',
              style: LifeOsTokens.heading2(
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
            Wrap(
              spacing: 8,
              children: [
                SecondaryButton(
                  onPressed: _importGpxDialog,
                  icon: LifeOsIcons.upload,
                  child: const Text('Import GPX'),
                ),
                SecondaryButton(
                  onPressed: runs.isEmpty
                      ? null
                      : () async {
                          final csv = ref
                              .read(fitnessRunningRepositoryProvider)
                              .exportRunsToCsv(runs);
                          await Clipboard.setData(ClipboardData(text: csv));
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Copied runs CSV to clipboard.'),
                              ),
                            );
                          }
                        },
                  icon: LifeOsIcons.download,
                  child: const Text('Export CSV'),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (routes.isNotEmpty) ...[
          for (final rt in routes)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: ElevatedCard(
                padding: const EdgeInsetsDirectional.all(12),
                child: Row(
                  children: [
                    const Icon(
                      LifeOsIcons.location,
                      color: LifeOsTokens.highlightCyan,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            rt.name,
                            style: LifeOsTokens.heading3(
                              color: Theme.of(context).colorScheme.onSurface,
                            ),
                          ),
                          Text(
                            '${RunningMath.formatDistance(rt.distanceMeters, useMiles: _useMiles)} · '
                            '+${rt.elevationGainMeters.toStringAsFixed(0)}m ele',
                            style: LifeOsTokens.caption(
                              color: surfaces.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    GhostButton(
                      onPressed: () async {
                        final list = (jsonDecode(rt.pointsJson) as List)
                            .whereType<Map<String, Object?>>()
                            .map(TrackPoint.fromJson)
                            .whereType<TrackPoint>()
                            .toList();
                        final gpx = GpxCodec.exportGpx(
                          name: rt.name,
                          points: list,
                        );
                        await Clipboard.setData(ClipboardData(text: gpx));
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Copied GPX XML to clipboard.'),
                            ),
                          );
                        }
                      },
                      child: const Text('Export GPX'),
                    ),
                  ],
                ),
              ),
            ),
        ],
        const SizedBox(height: 8),
        TextField(
          onChanged: (v) => setState(() => _journalQuery = v),
          decoration: const InputDecoration(
            prefixIcon: Icon(LifeOsIcons.search, size: 16),
            hintText: 'Search running journal...',
            isDense: true,
          ),
        ),
        const SizedBox(height: 10),
        if (filteredRuns.isEmpty)
          const EmptyState(
            icon: LifeOsIcons.fileText,
            title: 'No journal entries',
            subtitle: 'Notes and conditions from your runs appear here.',
          )
        else
          for (final item in filteredRuns)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: ElevatedCard(
                padding: const EdgeInsetsDirectional.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${item.activity.title} · ${DateFormat.yMMMd().format(item.activity.startedAt.toLocal())}',
                      style: LifeOsTokens.label(
                        color: Theme.of(context).colorScheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'RPE ${item.activity.rpe}/10'
                      '${item.run.weather.isNotEmpty ? ' · ${item.run.weather}' : ''}'
                      '${item.run.shoes.isNotEmpty ? ' · ${item.run.shoes}' : ''}',
                      style: LifeOsTokens.caption(color: surfaces.textMuted),
                    ),
                    if (item.activity.notes.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(item.activity.notes),
                    ],
                  ],
                ),
              ),
            ),
      ],
    );
  }
}

class _RunStatBox extends StatelessWidget {
  const _RunStatBox({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final surfaces = LifeOsSurfaceColors.of(context);
    return Container(
      width: 155,
      padding: const EdgeInsetsDirectional.all(12),
      decoration: BoxDecoration(
        color: surfaces.cardElevated,
        borderRadius: LifeOsTokens.borderRadius(LifeOsTokens.radiusMd),
        border: Border.all(color: surfaces.subtleBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: LifeOsTokens.caption(color: surfaces.textMuted)),
          const SizedBox(height: 4),
          Text(
            value,
            style: LifeOsTokens.heading2(
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
        ],
      ),
    );
  }
}
