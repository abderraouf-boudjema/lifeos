import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../core/services/core_providers.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/lifeos_widgets.dart';
import '../../data/fitness_running_repository.dart';

class BodyMetricsView extends ConsumerWidget {
  const BodyMetricsView({super.key});

  Future<void> _addBodyMetric(BuildContext context, WidgetRef ref) async {
    final weightCtrl = TextEditingController();
    final heightCtrl = TextEditingController();
    final waistCtrl = TextEditingController();
    final hrCtrl = TextEditingController();
    final bfCtrl = TextEditingController();
    final notesCtrl = TextEditingController();

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Log Body Metrics'),
        content: SizedBox(
          width: 440,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: weightCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Weight (kg)'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: heightCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Height (cm)'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: waistCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Waist Circumference (cm)',
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: hrCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Resting Heart Rate (bpm)',
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: bfCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Estimated Body Fat % (optional)',
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: notesCtrl,
                  decoration: const InputDecoration(labelText: 'Notes'),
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
            child: const Text('Save'),
          ),
        ],
      ),
    );

    if (ok == true) {
      await ref.read(fitnessRunningRepositoryProvider).recordBodyMetric(
            weightKg: double.tryParse(weightCtrl.text),
            heightCm: double.tryParse(heightCtrl.text),
            waistCm: double.tryParse(waistCtrl.text),
            restingHeartRate: int.tryParse(hrCtrl.text),
            bodyFatPercent: double.tryParse(bfCtrl.text),
            notes: notesCtrl.text,
            nowUtc: ref.read(clockProvider).nowUtc(),
          );
    }
    weightCtrl.dispose();
    heightCtrl.dispose();
    waistCtrl.dispose();
    hrCtrl.dispose();
    bfCtrl.dispose();
    notesCtrl.dispose();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final surfaces = LifeOsSurfaceColors.of(context);
    final metrics = ref.watch(bodyMetricsStreamProvider).value ?? const [];

    return ListView(
      padding: const EdgeInsetsDirectional.all(LifeOsTokens.spaceLg),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Body Metrics',
                  style: LifeOsTokens.heading2(
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
                Text(
                  'Neutral local tracking. Estimated body composition is informational only.',
                  style: LifeOsTokens.bodySmall(color: surfaces.textMuted),
                ),
              ],
            ),
            PrimaryButton(
              onPressed: () => _addBodyMetric(context, ref),
              icon: LifeOsIcons.add,
              child: const Text('Log Measurement'),
            ),
          ],
        ),
        const SizedBox(height: 14),
        if (metrics.isEmpty)
          ElevatedCard(
            padding: const EdgeInsetsDirectional.all(LifeOsTokens.spaceXl),
            child: EmptyState(
              icon: LifeOsIcons.activity,
              title: 'No body metrics logged',
              subtitle:
                  'Optionally record resting heart rate, weight, or measurements over time.',
              actionLabel: 'Log Measurement',
              onAction: () => _addBodyMetric(context, ref),
            ),
          )
        else
          for (final m in metrics)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: ElevatedCard(
                padding: const EdgeInsetsDirectional.all(12),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            DateFormat.yMMMd()
                                .add_Hm()
                                .format(m.recordedAt.toLocal()),
                            style: LifeOsTokens.label(
                              color: Theme.of(context).colorScheme.onSurface,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            [
                              if (m.weightKg != null) '${m.weightKg} kg',
                              if (m.waistCm != null) 'Waist ${m.waistCm} cm',
                              if (m.restingHeartRate != null)
                                'RHR ${m.restingHeartRate} bpm',
                              if (m.bodyFatPercent != null)
                                'Est. BF ${m.bodyFatPercent}%',
                            ].join(' · '),
                            style: LifeOsTokens.bodySmall(
                              color: surfaces.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
      ],
    );
  }
}

class RecoveryLoadView extends ConsumerWidget {
  const RecoveryLoadView({super.key});

  Future<void> _logRecovery(BuildContext context, WidgetRef ref) async {
    final sleepCtrl = TextEditingController(text: '7.5');
    final hrCtrl = TextEditingController();
    final notesCtrl = TextEditingController();
    int sleepQ = 4;
    int fatigue = 2;
    int soreness = 2;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: const Text('Log Recovery Check-In'),
          content: SizedBox(
            width: 440,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: sleepCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Sleep Duration (hours)',
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(child: Text('Sleep Quality: $sleepQ/5')),
                      Expanded(
                        child: Slider(
                          value: sleepQ.toDouble(),
                          min: 1,
                          max: 5,
                          divisions: 4,
                          onChanged: (v) => setS(() => sleepQ = v.round()),
                        ),
                      ),
                    ],
                  ),
                  Row(
                    children: [
                      Expanded(child: Text('Fatigue: $fatigue/5')),
                      Expanded(
                        child: Slider(
                          value: fatigue.toDouble(),
                          min: 1,
                          max: 5,
                          divisions: 4,
                          onChanged: (v) => setS(() => fatigue = v.round()),
                        ),
                      ),
                    ],
                  ),
                  Row(
                    children: [
                      Expanded(child: Text('Muscle Soreness: $soreness/5')),
                      Expanded(
                        child: Slider(
                          value: soreness.toDouble(),
                          min: 1,
                          max: 5,
                          divisions: 4,
                          onChanged: (v) => setS(() => soreness = v.round()),
                        ),
                      ),
                    ],
                  ),
                  TextField(
                    controller: hrCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Resting Heart Rate (optional)',
                    ),
                  ),
                  TextField(
                    controller: notesCtrl,
                    decoration: const InputDecoration(labelText: 'Notes'),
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
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );

    if (ok == true) {
      final now = ref.read(clockProvider).nowUtc();
      final local = now.toLocal();
      final dateStr =
          '${local.year.toString().padLeft(4, '0')}-'
          '${local.month.toString().padLeft(2, '0')}-'
          '${local.day.toString().padLeft(2, '0')}';
      await ref.read(fitnessRunningRepositoryProvider).recordRecoveryEntry(
            recordedDate: dateStr,
            sleepHours: double.tryParse(sleepCtrl.text) ?? 7.5,
            sleepQuality: sleepQ,
            fatigue: fatigue,
            muscleSoreness: soreness,
            restingHeartRate: int.tryParse(hrCtrl.text),
            notes: notesCtrl.text,
            nowUtc: now,
          );
    }
    sleepCtrl.dispose();
    hrCtrl.dispose();
    notesCtrl.dispose();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final surfaces = LifeOsSurfaceColors.of(context);
    final now = ref.watch(clockProvider).nowUtc();
    final weekAgo = now.subtract(const Duration(days: 7));
    final activities =
        ref.watch(allFitnessActivitiesProvider).value ?? const [];
    final recovery = ref.watch(recoveryEntriesStreamProvider).value ?? const [];

    final weeklyActivities =
        activities.where((a) => a.startedAt.isAfter(weekAgo)).toList();
    // Transparent session-RPE training load: sum(minutes * RPE).
    final weeklyLoad = weeklyActivities.fold<int>(
      0,
      (sum, a) => sum + ((a.durationSeconds ~/ 60) * a.rpe),
    );
    final latest = recovery.isNotEmpty ? recovery.first : null;
    final needsRest = latest != null &&
        (latest.fatigue >= 4 ||
            latest.muscleSoreness >= 4 ||
            latest.sleepQuality <= 2);

    return ListView(
      padding: const EdgeInsetsDirectional.all(LifeOsTokens.spaceLg),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Recovery & Training Load',
                  style: LifeOsTokens.heading2(
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
                Text(
                  'Transparent session-RPE load (minutes × RPE). Educational guidance only.',
                  style: LifeOsTokens.bodySmall(color: surfaces.textMuted),
                ),
              ],
            ),
            PrimaryButton(
              onPressed: () => _logRecovery(context, ref),
              icon: LifeOsIcons.add,
              child: const Text('Log Recovery'),
            ),
          ],
        ),
        const SizedBox(height: 14),
        DashboardCard(
          title: '7-Day Training Load: $weeklyLoad AU',
          subtitle:
              '${weeklyActivities.length} sessions in the last 7 days (Session-RPE Arbitrary Units)',
          icon: LifeOsIcons.heart,
          iconColor:
              needsRest ? LifeOsTokens.warning : LifeOsTokens.accentHealth,
          child: Text(
            needsRest
                ? 'Recommendation: Elevated fatigue, soreness, or low sleep quality reported. Favor a rest day or gentle mobility.'
                : 'Recovery signals look steady. Maintain planned rest days between harder efforts.',
            style: LifeOsTokens.bodySmall(
              color: needsRest ? LifeOsTokens.warning : surfaces.textMuted,
            ),
          ),
        ),
        const SizedBox(height: 14),
        if (recovery.isEmpty)
          const EmptyState(
            icon: LifeOsIcons.moon,
            title: 'No recovery check-ins yet',
            subtitle:
                'Log sleep, fatigue, and soreness to track long-term adaptation.',
          )
        else
          for (final r in recovery)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: ElevatedCard(
                padding: const EdgeInsetsDirectional.all(12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      r.recordedDate,
                      style: LifeOsTokens.label(
                        color: Theme.of(context).colorScheme.onSurface,
                      ),
                    ),
                    Text(
                      'Sleep ${r.sleepHours}h (Q${r.sleepQuality}/5) · '
                      'Fatigue ${r.fatigue}/5 · Soreness ${r.muscleSoreness}/5',
                      style: LifeOsTokens.bodySmall(color: surfaces.textMuted),
                    ),
                  ],
                ),
              ),
            ),
      ],
    );
  }
}
