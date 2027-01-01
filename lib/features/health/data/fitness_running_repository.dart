import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/database_provider.dart';
import '../../../core/utils/id_generator.dart';
import '../domain/running_math.dart';
import '../domain/training_plan_generator.dart';

class RunWithDetails {
  const RunWithDetails({
    required this.activity,
    required this.run,
  });

  final FitnessActivityRow activity;
  final RunningActivityRow run;
}

class FitnessRunningRepository {
  FitnessRunningRepository(this._db);

  final AppDatabase _db;
  static const _ids = UuidV4Generator();

  // ── Streams ───────────────────────────────────────────────────────────────

  Stream<List<FitnessActivityRow>> watchAllActivities() {
    return (_db.select(_db.fitnessActivities)
          ..where((t) => t.deletedAt.isNull())
          ..orderBy([(t) => OrderingTerm.desc(t.startedAt)]))
        .watch();
  }

  Stream<List<RunWithDetails>> watchRuns() {
    final query = _db.select(_db.fitnessActivities).join([
      innerJoin(
        _db.runningActivities,
        _db.runningActivities.activityId.equalsExp(_db.fitnessActivities.id),
      ),
    ])
      ..where(
        _db.fitnessActivities.deletedAt.isNull() &
            _db.runningActivities.deletedAt.isNull(),
      )
      ..orderBy([OrderingTerm.desc(_db.fitnessActivities.startedAt)]);

    return query.watch().map(
          (rows) => rows
              .map(
                (r) => RunWithDetails(
                  activity: r.readTable(_db.fitnessActivities),
                  run: r.readTable(_db.runningActivities),
                ),
              )
              .toList(growable: false),
        );
  }

  Stream<List<PersonalRecordRow>> watchPersonalRecords() {
    return (_db.select(_db.personalRecords)
          ..where((t) => t.deletedAt.isNull())
          ..orderBy([(t) => OrderingTerm.asc(t.distanceMeters)]))
        .watch();
  }

  Stream<List<RunningRouteRow>> watchRoutes() {
    return (_db.select(_db.runningRoutes)
          ..where((t) => t.deletedAt.isNull())
          ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]))
        .watch();
  }

  Stream<List<TrainingPlanRow>> watchTrainingPlans() {
    return (_db.select(_db.trainingPlans)
          ..where((t) => t.deletedAt.isNull())
          ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]))
        .watch();
  }

  Stream<List<PlannedWorkoutRow>> watchPlannedWorkouts(String planId) {
    return (_db.select(_db.plannedWorkouts)
          ..where((t) => t.planId.equals(planId) & t.deletedAt.isNull())
          ..orderBy([(t) => OrderingTerm.asc(t.scheduledDate)]))
        .watch();
  }

  Stream<List<PlannedWorkoutRow>> watchAllPlannedWorkouts() {
    return (_db.select(_db.plannedWorkouts)
          ..where((t) => t.deletedAt.isNull())
          ..orderBy([(t) => OrderingTerm.asc(t.scheduledDate)]))
        .watch();
  }

  Stream<List<ExerciseRow>> watchExercises() {
    return (_db.select(_db.exercises)
          ..where((t) => t.deletedAt.isNull())
          ..orderBy([(t) => OrderingTerm.asc(t.name)]))
        .watch();
  }

  Stream<List<BodyMetricRow>> watchBodyMetrics() {
    return (_db.select(_db.bodyMetrics)
          ..where((t) => t.deletedAt.isNull())
          ..orderBy([(t) => OrderingTerm.desc(t.recordedAt)]))
        .watch();
  }

  Stream<List<RecoveryEntryRow>> watchRecoveryEntries() {
    return (_db.select(_db.recoveryEntries)
          ..where((t) => t.deletedAt.isNull())
          ..orderBy([(t) => OrderingTerm.desc(t.recordedDate)]))
        .watch();
  }

  Stream<List<FitnessGoalRow>> watchFitnessGoals() {
    return (_db.select(_db.fitnessGoals)
          ..where((t) => t.deletedAt.isNull())
          ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]))
        .watch();
  }

  // ── Run Recording & PR Evaluation ─────────────────────────────────────────

  Future<({String activityId, String runningActivityId, List<String> newPrs})>
      recordRun({
    required String title,
    required String runType,
    required DateTime startedAt,
    required DateTime endedAt,
    required int durationSeconds,
    required double distanceMeters,
    required double elevationGainMeters,
    required bool isOfficialRace,
    required String gpsMode,
    int rpe = 5,
    int? avgHeartRate,
    String weather = '',
    String terrain = '',
    String shoes = '',
    String physicalCondition = '',
    String mentalState = '',
    String motivation = '',
    String notes = '',
    String? plannedWorkoutId,
    String? routeId,
    List<TrackPoint> points = const [],
    List<ComputedSplit> splits = const [],
    required DateTime nowUtc,
  }) async {
    final now = nowUtc.toUtc();
    final actId = _ids.nextId();
    final runId = _ids.nextId();

    final avgPace = RunningMath.paceSecPerKm(distanceMeters, durationSeconds);
    final avgSpeed = RunningMath.speedKmh(distanceMeters, durationSeconds);
    final bestPace = splits.isEmpty
        ? avgPace
        : splits
            .map((s) => s.paceSecPerKm)
            .where((p) => p > 0)
            .fold<double>(avgPace > 0 ? avgPace : 9999, (a, b) => a < b ? a : b);

    final achievedPrs = <String>[];

    await _db.transaction(() async {
      await _db.into(_db.fitnessActivities).insert(
            FitnessActivitiesCompanion.insert(
              id: actId,
              activityType: 'running',
              title: title.trim().isEmpty ? 'Run' : title.trim(),
              startedAt: startedAt.toUtc(),
              endedAt: Value(endedAt.toUtc()),
              durationSeconds: Value(durationSeconds),
              status: const Value('completed'),
              rpe: Value(rpe.clamp(1, 10)),
              notes: Value(notes),
              plannedWorkoutId: Value(plannedWorkoutId),
              routeId: Value(routeId),
              createdAt: now,
              updatedAt: now,
            ),
          );

      await _db.into(_db.runningActivities).insert(
            RunningActivitiesCompanion.insert(
              id: runId,
              activityId: actId,
              runType: Value(runType),
              distanceMeters: Value(distanceMeters),
              avgPaceSecPerKm: Value(avgPace),
              bestPaceSecPerKm: Value(bestPace),
              avgSpeedKmh: Value(avgSpeed),
              elevationGainMeters: Value(elevationGainMeters),
              avgHeartRate: Value(avgHeartRate),
              isOfficialRace: Value(isOfficialRace),
              gpsMode: Value(gpsMode),
              weather: Value(weather),
              terrain: Value(terrain),
              shoes: Value(shoes),
              physicalCondition: Value(physicalCondition),
              mentalState: Value(mentalState),
              motivation: Value(motivation),
              createdAt: now,
              updatedAt: now,
            ),
          );

      for (final sp in splits) {
        await _db.into(_db.runningSplits).insert(
              RunningSplitsCompanion.insert(
                id: _ids.nextId(),
                runningActivityId: runId,
                splitIndex: sp.splitIndex,
                distanceMeters: sp.distanceMeters,
                durationSeconds: sp.durationSeconds,
                paceSecPerKm: sp.paceSecPerKm,
                elevationChangeMeters: Value(sp.elevationChangeMeters),
                createdAt: now,
                updatedAt: now,
              ),
            );
      }

      for (final pt in points) {
        await _db.into(_db.gpsPoints).insert(
              GpsPointsCompanion.insert(
                id: _ids.nextId(),
                runningActivityId: runId,
                latitude: pt.latitude,
                longitude: pt.longitude,
                elevationMeters: Value(pt.elevationMeters),
                accuracyMeters: Value(pt.accuracyMeters),
                recordedAt: pt.recordedAt.toUtc(),
                createdAt: now,
                updatedAt: now,
              ),
            );
      }

      if (plannedWorkoutId != null) {
        await (_db.update(_db.plannedWorkouts)
              ..where((t) => t.id.equals(plannedWorkoutId)))
            .write(
          PlannedWorkoutsCompanion(
            status: const Value('completed'),
            completedActivityId: Value(actId),
            updatedAt: Value(now),
          ),
        );
      }

      // Evaluate Personal Records strictly when distance & duration support it.
      if (distanceMeters >= 400 && durationSeconds > 30) {
        final recordType = isOfficialRace ? 'official_race' : 'training';
        for (final target in RunningMath.prDistances) {
          if (distanceMeters >= target.meters) {
            final estTimeForTarget =
                (durationSeconds * (target.meters / distanceMeters)).round();
            final isExactOrNear =
                (distanceMeters - target.meters).abs() / target.meters <= 0.05;
            final actualType =
                isExactOrNear ? recordType : 'estimated';

            final existing = await (_db.select(_db.personalRecords)
                  ..where((t) =>
                      t.distanceKey.equals(target.key) & t.deletedAt.isNull()))
                .getSingleOrNull();

            if (existing == null || estTimeForTarget < existing.timeSeconds) {
              if (existing != null) {
                await (_db.update(_db.personalRecords)
                      ..where((t) => t.id.equals(existing.id)))
                    .write(
                  PersonalRecordsCompanion(
                    deletedAt: Value(now),
                    updatedAt: Value(now),
                  ),
                );
              }
              await _db.into(_db.personalRecords).insert(
                    PersonalRecordsCompanion.insert(
                      id: _ids.nextId(),
                      distanceKey: target.key,
                      distanceMeters: target.meters,
                      timeSeconds: estTimeForTarget,
                      paceSecPerKm: RunningMath.paceSecPerKm(
                        target.meters,
                        estTimeForTarget,
                      ),
                      recordType: Value(actualType),
                      activityId: Value(actId),
                      achievedAt: startedAt.toUtc(),
                      createdAt: now,
                      updatedAt: now,
                    ),
                  );
              achievedPrs.add(target.label);
            }
          }
        }
      }

      // Evaluate safe running achievements (never reward overtraining).
      await _evaluateRunningAchievements(now: now);
    });

    return (
      activityId: actId,
      runningActivityId: runId,
      newPrs: achievedPrs,
    );
  }

  Future<void> _evaluateRunningAchievements({required DateTime now}) async {
    final runs = await (_db.select(_db.runningActivities)
          ..where((t) => t.deletedAt.isNull()))
        .get();
    final totalKm =
        runs.fold<double>(0.0, (s, r) => s + r.distanceMeters) / 1000.0;
    final maxRunKm = runs.fold<double>(
      0.0,
      (m, r) => (r.distanceMeters / 1000.0) > m ? (r.distanceMeters / 1000.0) : m,
    );

    final existingKeys = (await (_db.select(_db.userAchievements)
              ..where((t) => t.deletedAt.isNull()))
            .get())
        .map((r) => r.achievementKey)
        .toSet();

    final checks = <({String key, String title, String desc, int xp, bool ok})>[
      (
        key: 'run_first_run',
        title: 'First Run',
        desc: 'Complete your first recorded run.',
        xp: 50,
        ok: runs.isNotEmpty,
      ),
      (
        key: 'run_first_5k',
        title: 'First 5K',
        desc: 'Complete a run of 5 km or more.',
        xp: 120,
        ok: maxRunKm >= 5.0,
      ),
      (
        key: 'run_first_10k',
        title: 'First 10K',
        desc: 'Complete a run of 10 km or more.',
        xp: 200,
        ok: maxRunKm >= 10.0,
      ),
      (
        key: 'run_100_km',
        title: '100 km Foundation',
        desc: 'Accumulate 100 km of total running distance.',
        xp: 300,
        ok: totalKm >= 100.0,
      ),
      (
        key: 'run_10_runs',
        title: '10 Runs Completed',
        desc: 'Build consistency with 10 completed runs.',
        xp: 150,
        ok: runs.length >= 10,
      ),
    ];

    for (final c in checks) {
      if (!c.ok || existingKeys.contains(c.key)) continue;
      await _db.into(_db.userAchievements).insert(
            UserAchievementsCompanion.insert(
              id: _ids.nextId(),
              achievementKey: c.key,
              title: c.title,
              category: 'Running',
              description: c.desc,
              xpReward: Value(c.xp),
              unlockedAt: now,
              createdAt: now,
              updatedAt: now,
            ),
          );
    }
  }

  Future<void> updateRunMetadata({
    required String activityId,
    required String runningActivityId,
    required int rpe,
    required String weather,
    required String terrain,
    required String shoes,
    required String physicalCondition,
    required String mentalState,
    required String notes,
    required DateTime nowUtc,
  }) async {
    final now = nowUtc.toUtc();
    await _db.transaction(() async {
      await (_db.update(_db.fitnessActivities)
            ..where((t) => t.id.equals(activityId)))
          .write(
        FitnessActivitiesCompanion(
          rpe: Value(rpe.clamp(1, 10)),
          notes: Value(notes),
          updatedAt: Value(now),
        ),
      );
      await (_db.update(_db.runningActivities)
            ..where((t) => t.id.equals(runningActivityId)))
          .write(
        RunningActivitiesCompanion(
          weather: Value(weather),
          terrain: Value(terrain),
          shoes: Value(shoes),
          physicalCondition: Value(physicalCondition),
          mentalState: Value(mentalState),
          updatedAt: Value(now),
        ),
      );
    });
  }

  // ── Training Plans & Calendar ─────────────────────────────────────────────

  Future<String> createGeneratedPlan({
    required String name,
    required RunningGoalType goalType,
    required double baselineWeeklyKm,
    required double baselineLongestRunKm,
    required int weeklyDays,
    required int maxSessionMinutes,
    required DateTime startDate,
    DateTime? targetDate,
    bool hasInjuryHistory = false,
    required DateTime nowUtc,
  }) async {
    final now = nowUtc.toUtc();
    final planId = _ids.nextId();
    final workouts = TrainingPlanGenerator.generate(
      goalType: goalType,
      baselineWeeklyKm: baselineWeeklyKm,
      baselineLongestRunKm: baselineLongestRunKm,
      weeklyDays: weeklyDays,
      maxSessionMinutes: maxSessionMinutes,
      startDate: startDate,
      targetDate: targetDate,
      hasInjuryHistory: hasInjuryHistory,
    );

    final startStr =
        '${startDate.year.toString().padLeft(4, '0')}-'
        '${startDate.month.toString().padLeft(2, '0')}-'
        '${startDate.day.toString().padLeft(2, '0')}';
    final targetStr = targetDate == null
        ? null
        : '${targetDate.year.toString().padLeft(4, '0')}-'
            '${targetDate.month.toString().padLeft(2, '0')}-'
            '${targetDate.day.toString().padLeft(2, '0')}';

    await _db.transaction(() async {
      await _db.into(_db.trainingPlans).insert(
            TrainingPlansCompanion.insert(
              id: planId,
              name: name.trim(),
              goalType: goalType.dbValue,
              currentPhase: Value(
                workouts.isNotEmpty
                    ? workouts.first.phase.dbValue
                    : TrainingPhaseType.initialAssessment.dbValue,
              ),
              startDate: startStr,
              targetDate: Value(targetStr),
              weeklyDays: Value(weeklyDays),
              baselineWeeklyKm: Value(baselineWeeklyKm),
              baselineLongestRunKm: Value(baselineLongestRunKm),
              status: const Value('active'),
              createdAt: now,
              updatedAt: now,
            ),
          );

      for (final w in workouts) {
        await _db.into(_db.plannedWorkouts).insert(
              PlannedWorkoutsCompanion.insert(
                id: _ids.nextId(),
                planId: planId,
                scheduledDate: w.scheduledDate,
                weekNumber: Value(w.weekNumber),
                phase: Value(w.phase.dbValue),
                sessionType: w.sessionType,
                title: w.title,
                objective: Value(w.objective),
                warmup: Value(w.warmup),
                mainSet: Value(w.mainSet),
                cooldown: Value(w.cooldown),
                targetIntensity: Value(w.targetIntensity),
                estimatedDurationMinutes: Value(w.estimatedDurationMinutes),
                estimatedDistanceKm: Value(w.estimatedDistanceKm),
                instructions: Value(w.instructions),
                recoveryGuidance: Value(w.recoveryGuidance),
                status: const Value('planned'),
                createdAt: now,
                updatedAt: now,
              ),
            );
      }
    });
    return planId;
  }

  Future<void> rescheduleWorkout({
    required String workoutId,
    required String newDate,
    required DateTime nowUtc,
  }) async {
    await (_db.update(_db.plannedWorkouts)
          ..where((t) => t.id.equals(workoutId)))
        .write(
      PlannedWorkoutsCompanion(
        scheduledDate: Value(newDate),
        status: const Value('rescheduled'),
        updatedAt: Value(nowUtc.toUtc()),
      ),
    );
  }

  Future<String> recordTrainingFeedback({
    required String activityId,
    String? plannedWorkoutId,
    required int rpe,
    required int fatigue,
    required int muscleSoreness,
    required int sleepQuality,
    required String perceivedDifficulty,
    required bool painReported,
    required bool illnessReported,
    String notes = '',
    required DateTime nowUtc,
  }) async {
    final now = nowUtc.toUtc();
    final rec = AdaptiveTrainingAdvisor.evaluateFeedback(
      rpe: rpe,
      fatigue: fatigue,
      soreness: muscleSoreness,
      sleepQuality: sleepQuality,
      perceivedDifficulty: perceivedDifficulty,
      painReported: painReported,
      illnessReported: illnessReported,
    );
    await _db.into(_db.trainingFeedbacks).insert(
          TrainingFeedbacksCompanion.insert(
            id: _ids.nextId(),
            activityId: activityId,
            plannedWorkoutId: Value(plannedWorkoutId),
            rpe: Value(rpe),
            fatigue: Value(fatigue),
            muscleSoreness: Value(muscleSoreness),
            sleepQuality: Value(sleepQuality),
            perceivedDifficulty: Value(perceivedDifficulty),
            painReported: Value(painReported),
            illnessReported: Value(illnessReported),
            recommendation: Value(rec),
            notes: Value(notes),
            recordedAt: now,
            createdAt: now,
            updatedAt: now,
          ),
        );
    return rec;
  }

  // ── Routes & GPX ──────────────────────────────────────────────────────────

  Future<String> saveRoute({
    required String name,
    required List<TrackPoint> points,
    String description = '',
    String notes = '',
    required DateTime nowUtc,
  }) async {
    final now = nowUtc.toUtc();
    final id = _ids.nextId();
    final metrics = RunningMath.computeDistanceAndElevation(points);
    await _db.into(_db.runningRoutes).insert(
          RunningRoutesCompanion.insert(
            id: id,
            name: name.trim(),
            description: Value(description.trim()),
            distanceMeters: Value(metrics.distanceMeters),
            elevationGainMeters: Value(metrics.elevationGainMeters),
            pointsJson: Value(jsonEncode(points.map((e) => e.toJson()).toList())),
            notes: Value(notes.trim()),
            createdAt: now,
            updatedAt: now,
          ),
        );
    return id;
  }

  // ── Fitness, Strength, Body Metrics, Recovery, Goals ──────────────────────

  Future<void> ensureDefaultExercises(DateTime nowUtc) async {
    final existing = await (_db.select(_db.exercises)
          ..where((t) => t.deletedAt.isNull()))
        .get();
    if (existing.isNotEmpty) return;
    final now = nowUtc.toUtc();
    const defaults = [
      ('Push-Ups', 'upper_body', 'Controlled tempo, full range of motion.'),
      ('Pull-Ups', 'upper_body', 'Full hang to chin over bar.'),
      ('Goblet Squats', 'lower_body', 'Keep torso upright and knees tracking.'),
      ('Romanian Deadlifts', 'lower_body', 'Hinge at hips with neutral spine.'),
      ('Single-Leg Calf Raises', 'lower_body', 'Essential for Achilles & running durability.'),
      ('Plank', 'core', 'Brace core and glutes evenly.'),
      ('Dead Bug', 'core', 'Keep lower back pressed gently to floor.'),
      ('Hip 90/90 Mobility', 'mobility', 'Controlled internal/external hip rotation.'),
      ('Ankle Dorsiflexion Drills', 'mobility', 'Knee-over-toe controlled pulses.'),
    ];
    for (final (name, cat, inst) in defaults) {
      await _db.into(_db.exercises).insert(
            ExercisesCompanion.insert(
              id: _ids.nextId(),
              name: name,
              category: cat,
              instructions: Value(inst),
              isCustom: const Value(false),
              createdAt: now,
              updatedAt: now,
            ),
          );
    }
  }

  Future<String> recordFitnessSession({
    required String activityType,
    required String title,
    required int durationMinutes,
    required int rpe,
    String notes = '',
    List<({String exerciseName, int reps, double weightKg, int sets})> sets =
        const [],
    required DateTime nowUtc,
  }) async {
    final now = nowUtc.toUtc();
    final actId = _ids.nextId();
    await _db.transaction(() async {
      await _db.into(_db.fitnessActivities).insert(
            FitnessActivitiesCompanion.insert(
              id: actId,
              activityType: activityType,
              title: title.trim(),
              startedAt: now.subtract(Duration(minutes: durationMinutes)),
              endedAt: Value(now),
              durationSeconds: Value(durationMinutes * 60),
              status: const Value('completed'),
              rpe: Value(rpe.clamp(1, 10)),
              notes: Value(notes),
              createdAt: now,
              updatedAt: now,
            ),
          );
      var setIdx = 1;
      for (final s in sets) {
        for (var i = 0; i < s.sets; i++) {
          await _db.into(_db.exerciseSets).insert(
                ExerciseSetsCompanion.insert(
                  id: _ids.nextId(),
                  activityId: actId,
                  exerciseName: s.exerciseName,
                  setNumber: Value(setIdx++),
                  reps: Value(s.reps),
                  weightKg: Value(s.weightKg),
                  createdAt: now,
                  updatedAt: now,
                ),
              );
        }
      }
    });
    return actId;
  }

  Future<void> recordBodyMetric({
    double? weightKg,
    double? heightCm,
    double? waistCm,
    int? restingHeartRate,
    double? bodyFatPercent,
    int? bpSystolic,
    int? bpDiastolic,
    String? customLabel,
    double? customValue,
    String notes = '',
    required DateTime nowUtc,
  }) async {
    final now = nowUtc.toUtc();
    await _db.into(_db.bodyMetrics).insert(
          BodyMetricsCompanion.insert(
            id: _ids.nextId(),
            recordedAt: now,
            weightKg: Value(weightKg),
            heightCm: Value(heightCm),
            waistCm: Value(waistCm),
            restingHeartRate: Value(restingHeartRate),
            bodyFatPercent: Value(bodyFatPercent),
            bloodPressureSystolic: Value(bpSystolic),
            bloodPressureDiastolic: Value(bpDiastolic),
            customLabel: Value(customLabel),
            customValue: Value(customValue),
            notes: Value(notes),
            createdAt: now,
            updatedAt: now,
          ),
        );
  }

  Future<void> recordRecoveryEntry({
    required String recordedDate,
    required double sleepHours,
    required int sleepQuality,
    required int fatigue,
    required int muscleSoreness,
    int? restingHeartRate,
    String notes = '',
    required DateTime nowUtc,
  }) async {
    final now = nowUtc.toUtc();
    await _db.into(_db.recoveryEntries).insert(
          RecoveryEntriesCompanion.insert(
            id: _ids.nextId(),
            recordedDate: recordedDate,
            sleepHours: Value(sleepHours),
            sleepQuality: Value(sleepQuality.clamp(1, 5)),
            fatigue: Value(fatigue.clamp(1, 5)),
            muscleSoreness: Value(muscleSoreness.clamp(1, 5)),
            restingHeartRate: Value(restingHeartRate),
            notes: Value(notes),
            createdAt: now,
            updatedAt: now,
          ),
        );
  }

  Future<void> addFitnessGoal({
    required String title,
    required String category,
    required double targetValue,
    required String unit,
    DateTime? targetDate,
    required DateTime nowUtc,
  }) async {
    final now = nowUtc.toUtc();
    await _db.into(_db.fitnessGoals).insert(
          FitnessGoalsCompanion.insert(
            id: _ids.nextId(),
            title: title.trim(),
            category: Value(category),
            targetValue: Value(targetValue),
            unit: Value(unit),
            targetDate: Value(targetDate),
            createdAt: now,
            updatedAt: now,
          ),
        );
  }

  String exportRunsToCsv(List<RunWithDetails> runs) {
    final buf = StringBuffer()
      ..writeln(
        'date,title,run_type,distance_km,duration_sec,avg_pace_sec_per_km,elevation_gain_m,rpe,official_race',
      );
    for (final item in runs) {
      final safeTitle = '"${item.activity.title.replaceAll('"', '""')}"';
      buf.writeln(
        '${item.activity.startedAt.toIso8601String()},'
        '$safeTitle,'
        '${item.run.runType},'
        '${(item.run.distanceMeters / 1000.0).toStringAsFixed(3)},'
        '${item.activity.durationSeconds},'
        '${item.run.avgPaceSecPerKm.toStringAsFixed(1)},'
        '${item.run.elevationGainMeters.toStringAsFixed(1)},'
        '${item.activity.rpe},'
        '${item.run.isOfficialRace}',
      );
    }
    return buf.toString();
  }
}

final fitnessRunningRepositoryProvider =
    Provider<FitnessRunningRepository>((ref) {
  return FitnessRunningRepository(ref.watch(appDatabaseProvider));
});

final runsStreamProvider = StreamProvider<List<RunWithDetails>>((ref) {
  return ref.watch(fitnessRunningRepositoryProvider).watchRuns();
});

final allFitnessActivitiesProvider =
    StreamProvider<List<FitnessActivityRow>>((ref) {
  return ref.watch(fitnessRunningRepositoryProvider).watchAllActivities();
});

final personalRecordsStreamProvider =
    StreamProvider<List<PersonalRecordRow>>((ref) {
  return ref.watch(fitnessRunningRepositoryProvider).watchPersonalRecords();
});

final runningRoutesStreamProvider =
    StreamProvider<List<RunningRouteRow>>((ref) {
  return ref.watch(fitnessRunningRepositoryProvider).watchRoutes();
});

final trainingPlansStreamProvider =
    StreamProvider<List<TrainingPlanRow>>((ref) {
  return ref.watch(fitnessRunningRepositoryProvider).watchTrainingPlans();
});

final allPlannedWorkoutsStreamProvider =
    StreamProvider<List<PlannedWorkoutRow>>((ref) {
  return ref.watch(fitnessRunningRepositoryProvider).watchAllPlannedWorkouts();
});

final exercisesStreamProvider = StreamProvider<List<ExerciseRow>>((ref) {
  return ref.watch(fitnessRunningRepositoryProvider).watchExercises();
});

final bodyMetricsStreamProvider = StreamProvider<List<BodyMetricRow>>((ref) {
  return ref.watch(fitnessRunningRepositoryProvider).watchBodyMetrics();
});

final recoveryEntriesStreamProvider =
    StreamProvider<List<RecoveryEntryRow>>((ref) {
  return ref.watch(fitnessRunningRepositoryProvider).watchRecoveryEntries();
});

final fitnessGoalsStreamProvider = StreamProvider<List<FitnessGoalRow>>((ref) {
  return ref.watch(fitnessRunningRepositoryProvider).watchFitnessGoals();
});
