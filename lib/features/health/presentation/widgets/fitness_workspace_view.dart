import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../core/database/app_database.dart';
import '../../../../core/database/database_provider.dart';
import '../../../../core/services/core_providers.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/id_generator.dart';
import '../../../../core/widgets/lifeos_widgets.dart';
import '../../data/fitness_running_repository.dart';

class FitnessWorkspaceView extends ConsumerStatefulWidget {
  const FitnessWorkspaceView({super.key});

  @override
  ConsumerState<FitnessWorkspaceView> createState() =>
      _FitnessWorkspaceViewState();
}

class _FitnessWorkspaceViewState extends ConsumerState<FitnessWorkspaceView> {
  String _exerciseCategory = 'all';

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      ref
          .read(fitnessRunningRepositoryProvider)
          .ensureDefaultExercises(ref.read(clockProvider).nowUtc());
    });
  }

  Future<void> _logWorkoutDialog(List<ExerciseRow> exercises) async {
    final titleCtrl = TextEditingController(text: 'Strength & Durability');
    final durCtrl = TextEditingController(text: '45');
    final repsCtrl = TextEditingController(text: '10');
    final weightCtrl = TextEditingController(text: '20');
    final setsCtrl = TextEditingController(text: '3');
    final notesCtrl = TextEditingController();
    String actType = 'strength';
    String selectedEx =
        exercises.isNotEmpty ? exercises.first.name : 'Goblet Squats';
    int rpe = 6;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: const Text('Log Fitness Session'),
          content: SizedBox(
            width: 480,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<String>(
                    initialValue: actType,
                    decoration: const InputDecoration(labelText: 'Activity Type'),
                    items: const [
                      DropdownMenuItem(value: 'strength', child: Text('Strength Training')),
                      DropdownMenuItem(value: 'mobility', child: Text('Mobility / Stretching')),
                      DropdownMenuItem(value: 'walking', child: Text('Walking')),
                      DropdownMenuItem(value: 'cycling', child: Text('Cycling')),
                      DropdownMenuItem(value: 'boxing', child: Text('Boxing')),
                      DropdownMenuItem(value: 'hiking', child: Text('Hiking')),
                      DropdownMenuItem(value: 'swimming', child: Text('Swimming')),
                      DropdownMenuItem(value: 'custom', child: Text('Custom Activity')),
                    ],
                    onChanged: (v) => setS(() => actType = v ?? 'strength'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: titleCtrl,
                    decoration: const InputDecoration(labelText: 'Session Title'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: durCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Duration (minutes)',
                    ),
                  ),
                  if (actType == 'strength' && exercises.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                      initialValue: selectedEx,
                      decoration: const InputDecoration(labelText: 'Primary Exercise'),
                      items: [
                        for (final e in exercises)
                          DropdownMenuItem(value: e.name, child: Text(e.name)),
                      ],
                      onChanged: (v) => setS(() => selectedEx = v ?? selectedEx),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: setsCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(labelText: 'Sets'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            controller: repsCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(labelText: 'Reps'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            controller: weightCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(labelText: 'Weight (kg)'),
                          ),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(child: Text('Session RPE: $rpe / 10')),
                      Expanded(
                        child: Slider(
                          value: rpe.toDouble(),
                          min: 1,
                          max: 10,
                          divisions: 9,
                          onChanged: (v) => setS(() => rpe = v.round()),
                        ),
                      ),
                    ],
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
              child: const Text('Save Session'),
            ),
          ],
        ),
      ),
    );

    if (ok == true && titleCtrl.text.trim().isNotEmpty) {
      final sets = actType == 'strength'
          ? [
              (
                exerciseName: selectedEx,
                sets: int.tryParse(setsCtrl.text) ?? 3,
                reps: int.tryParse(repsCtrl.text) ?? 10,
                weightKg: double.tryParse(weightCtrl.text) ?? 0.0,
              ),
            ]
          : <({String exerciseName, int reps, double weightKg, int sets})>[];
      await ref.read(fitnessRunningRepositoryProvider).recordFitnessSession(
            activityType: actType,
            title: titleCtrl.text,
            durationMinutes: int.tryParse(durCtrl.text) ?? 30,
            rpe: rpe,
            notes: notesCtrl.text,
            sets: sets,
            nowUtc: ref.read(clockProvider).nowUtc(),
          );
    }
    titleCtrl.dispose();
    durCtrl.dispose();
    repsCtrl.dispose();
    weightCtrl.dispose();
    setsCtrl.dispose();
    notesCtrl.dispose();
  }

  Future<void> _addCustomExercise() async {
    final nameCtrl = TextEditingController();
    final instCtrl = TextEditingController();
    String cat = 'upper_body';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: const Text('Add Custom Exercise'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                autofocus: true,
                decoration: const InputDecoration(labelText: 'Exercise Name'),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: cat,
                decoration: const InputDecoration(labelText: 'Category'),
                items: const [
                  DropdownMenuItem(value: 'upper_body', child: Text('Upper Body')),
                  DropdownMenuItem(value: 'lower_body', child: Text('Lower Body')),
                  DropdownMenuItem(value: 'core', child: Text('Core')),
                  DropdownMenuItem(value: 'full_body', child: Text('Full Body')),
                  DropdownMenuItem(value: 'calisthenics', child: Text('Calisthenics')),
                  DropdownMenuItem(value: 'functional', child: Text('Functional Strength')),
                  DropdownMenuItem(value: 'mobility', child: Text('Mobility')),
                ],
                onChanged: (v) => setS(() => cat = v ?? 'upper_body'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: instCtrl,
                decoration: const InputDecoration(labelText: 'Form Cues / Notes'),
              ),
            ],
          ),
          actions: [
            GhostButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            PrimaryButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Add'),
            ),
          ],
        ),
      ),
    );
    if (ok == true && nameCtrl.text.trim().isNotEmpty) {
      final db = ref.read(appDatabaseProvider);
      final now = ref.read(clockProvider).nowUtc();
      await db.into(db.exercises).insert(
            ExercisesCompanion.insert(
              id: const UuidV4Generator().nextId(),
              name: nameCtrl.text.trim(),
              category: cat,
              instructions: Value(instCtrl.text.trim()),
              isCustom: const Value(true),
              createdAt: now,
              updatedAt: now,
            ),
          );
    }
    nameCtrl.dispose();
    instCtrl.dispose();
  }

  Future<void> _addFitnessGoal() async {
    final titleCtrl = TextEditingController();
    final targetCtrl = TextEditingController(text: '3');
    final unitCtrl = TextEditingController(text: 'sessions/week');
    String cat = 'strength';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: const Text('Add Fitness Goal'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleCtrl,
                autofocus: true,
                decoration: const InputDecoration(labelText: 'Goal Title'),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: cat,
                decoration: const InputDecoration(labelText: 'Category'),
                items: const [
                  DropdownMenuItem(value: 'running', child: Text('Running')),
                  DropdownMenuItem(value: 'strength', child: Text('Strength')),
                  DropdownMenuItem(value: 'mobility', child: Text('Mobility')),
                  DropdownMenuItem(value: 'consistency', child: Text('Consistency')),
                ],
                onChanged: (v) => setS(() => cat = v ?? 'strength'),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: targetCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Target'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: unitCtrl,
                      decoration: const InputDecoration(labelText: 'Unit'),
                    ),
                  ),
                ],
              ),
            ],
          ),
          actions: [
            GhostButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            PrimaryButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Save Goal'),
            ),
          ],
        ),
      ),
    );
    if (ok == true && titleCtrl.text.trim().isNotEmpty) {
      await ref.read(fitnessRunningRepositoryProvider).addFitnessGoal(
            title: titleCtrl.text,
            category: cat,
            targetValue: double.tryParse(targetCtrl.text) ?? 1.0,
            unit: unitCtrl.text.trim(),
            nowUtc: ref.read(clockProvider).nowUtc(),
          );
    }
    titleCtrl.dispose();
    targetCtrl.dispose();
    unitCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final surfaces = LifeOsSurfaceColors.of(context);
    final activities =
        ref.watch(allFitnessActivitiesProvider).value ?? const [];
    final exercises = ref.watch(exercisesStreamProvider).value ?? const [];
    final goals = ref.watch(fitnessGoalsStreamProvider).value ?? const [];

    final nonRunSessions = activities
        .where((a) => a.activityType != 'running')
        .toList();
    final filteredEx = exercises.where((e) {
      if (_exerciseCategory != 'all' && e.category != _exerciseCategory) {
        return false;
      }
      return true;
    }).toList();

    return ListView(
      padding: const EdgeInsetsDirectional.all(LifeOsTokens.spaceLg),
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: WrapAlignment.spaceBetween,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Fitness & Conditioning',
                  style: LifeOsTokens.heading2(
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
                Text(
                  'Strength, mobility, cross-training, and athletic durability.',
                  style: LifeOsTokens.bodySmall(color: surfaces.textMuted),
                ),
              ],
            ),
            Wrap(
              spacing: 8,
              children: [
                SecondaryButton(
                  onPressed: _addCustomExercise,
                  icon: LifeOsIcons.add,
                  child: const Text('New Exercise'),
                ),
                SecondaryButton(
                  onPressed: _addFitnessGoal,
                  icon: LifeOsIcons.goals,
                  child: const Text('New Goal'),
                ),
                PrimaryButton(
                  onPressed: () => _logWorkoutDialog(exercises),
                  icon: LifeOsIcons.add,
                  child: const Text('Log Workout'),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 14),
        DashboardCard(
          title: 'Recent Fitness Sessions',
          subtitle: '${nonRunSessions.length} strength, mobility & cross-training sessions',
          icon: LifeOsIcons.activity,
          iconColor: LifeOsTokens.accentHealth,
          child: nonRunSessions.isEmpty
              ? Text(
                  'No strength or mobility sessions logged yet.',
                  style: LifeOsTokens.bodySmall(color: surfaces.textMuted),
                )
              : Column(
                  children: [
                    for (final s in nonRunSessions.take(8))
                      ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text(s.title),
                        subtitle: Text(
                          '${s.activityType.toUpperCase()} · ${DateFormat.yMMMd().format(s.startedAt.toLocal())}',
                        ),
                        trailing: Text(
                          '${(s.durationSeconds / 60).round()}m · RPE ${s.rpe}/10',
                          style: LifeOsTokens.numeric(
                            color: LifeOsTokens.accentHealth,
                          ),
                        ),
                      ),
                  ],
                ),
        ),
        if (goals.isNotEmpty) ...[
          const SizedBox(height: 14),
          DashboardCard(
            title: 'Fitness Goals',
            subtitle: '${goals.length} active targets',
            icon: LifeOsIcons.goals,
            iconColor: LifeOsTokens.primary,
            child: Column(
              children: [
                for (final g in goals)
                  ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(g.title),
                    subtitle: Text(g.category.toUpperCase()),
                    trailing: Text('${g.currentValue} / ${g.targetValue} ${g.unit}'),
                  ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 14),
        Text(
          'Exercise & Mobility Library',
          style: LifeOsTokens.heading3(
            color: Theme.of(context).colorScheme.onSurface,
          ),
        ),
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final cat in const [
                'all',
                'upper_body',
                'lower_body',
                'core',
                'mobility',
                'calisthenics',
                'functional',
              ]) ...[
                ChoiceChip(
                  label: Text(cat.replaceAll('_', ' ').toUpperCase()),
                  selected: _exerciseCategory == cat,
                  onSelected: (_) => setState(() => _exerciseCategory = cat),
                ),
                const SizedBox(width: 6),
              ],
            ],
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final ex in filteredEx)
              SizedBox(
                width: 260,
                child: ElevatedCard(
                  padding: const EdgeInsetsDirectional.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      StatusBadge(
                        label: ex.category.replaceAll('_', ' ').toUpperCase(),
                        color: LifeOsTokens.accentHealth,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        ex.name,
                        style: LifeOsTokens.label(
                          color: Theme.of(context).colorScheme.onSurface,
                        ),
                      ),
                      if (ex.instructions.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          ex.instructions,
                          style: LifeOsTokens.caption(
                            color: surfaces.textMuted,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}
