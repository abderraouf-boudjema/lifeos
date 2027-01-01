import 'package:drift/drift.dart';

import 'table_mixins.dart';

@DataClassName('FitnessActivityRow')
@TableIndex(name: 'idx_fitness_activities_type', columns: {#activityType})
@TableIndex(name: 'idx_fitness_activities_started', columns: {#startedAt})
@TableIndex(name: 'idx_fitness_activities_deleted_at', columns: {#deletedAt})
class FitnessActivities extends Table with SyncableTable {
  /// `running`, `strength`, `mobility`, `walking`, `cycling`, `boxing`,
  /// `hiking`, `swimming`, `custom`.
  TextColumn get activityType => text()();
  TextColumn get title => text().withLength(min: 1, max: 200)();
  DateTimeColumn get startedAt => dateTime()();
  DateTimeColumn get endedAt => dateTime().nullable()();
  IntColumn get durationSeconds => integer().withDefault(const Constant(0))();

  /// `active`, `paused`, `completed`, `interrupted`.
  TextColumn get status => text().withDefault(const Constant('completed'))();
  IntColumn get rpe => integer().withDefault(const Constant(5))();
  TextColumn get notes => text().withDefault(const Constant(''))();
  TextColumn get plannedWorkoutId => text().nullable()();
  TextColumn get routeId => text().nullable()();
}

@DataClassName('RunningActivityRow')
@TableIndex(name: 'idx_running_activities_act', columns: {#activityId})
@TableIndex(name: 'idx_running_activities_type', columns: {#runType})
@TableIndex(name: 'idx_running_activities_deleted_at', columns: {#deletedAt})
class RunningActivities extends Table with SyncableTable {
  TextColumn get activityId => text().references(FitnessActivities, #id)();

  /// `easy`, `long`, `recovery`, `tempo`, `interval`, `fartlek`, `hill`,
  /// `race`, `free`.
  TextColumn get runType => text().withDefault(const Constant('easy'))();
  RealColumn get distanceMeters => real().withDefault(const Constant(0.0))();
  RealColumn get avgPaceSecPerKm => real().withDefault(const Constant(0.0))();
  RealColumn get bestPaceSecPerKm => real().withDefault(const Constant(0.0))();
  RealColumn get avgSpeedKmh => real().withDefault(const Constant(0.0))();
  RealColumn get elevationGainMeters =>
      real().withDefault(const Constant(0.0))();
  IntColumn get avgHeartRate => integer().nullable()();
  BoolColumn get isOfficialRace =>
      boolean().withDefault(const Constant(false))();

  /// `manual`, `gps`, `gpx_route`.
  TextColumn get gpsMode => text().withDefault(const Constant('manual'))();
  TextColumn get weather => text().withDefault(const Constant(''))();
  TextColumn get terrain => text().withDefault(const Constant(''))();
  TextColumn get shoes => text().withDefault(const Constant(''))();
  TextColumn get physicalCondition => text().withDefault(const Constant(''))();
  TextColumn get mentalState => text().withDefault(const Constant(''))();
  TextColumn get motivation => text().withDefault(const Constant(''))();
}

@DataClassName('RunningSplitRow')
@TableIndex(name: 'idx_running_splits_run', columns: {#runningActivityId})
@TableIndex(name: 'idx_running_splits_deleted_at', columns: {#deletedAt})
class RunningSplits extends Table with SyncableTable {
  TextColumn get runningActivityId =>
      text().references(RunningActivities, #id)();
  IntColumn get splitIndex => integer()();
  RealColumn get distanceMeters => real()();
  IntColumn get durationSeconds => integer()();
  RealColumn get paceSecPerKm => real()();
  RealColumn get elevationChangeMeters =>
      real().withDefault(const Constant(0.0))();
}

@DataClassName('GpsPointRow')
@TableIndex(name: 'idx_gps_points_run', columns: {#runningActivityId})
@TableIndex(name: 'idx_gps_points_deleted_at', columns: {#deletedAt})
class GpsPoints extends Table with SyncableTable {
  TextColumn get runningActivityId =>
      text().references(RunningActivities, #id)();
  RealColumn get latitude => real()();
  RealColumn get longitude => real()();
  RealColumn get elevationMeters => real().nullable()();
  RealColumn get accuracyMeters => real().nullable()();
  DateTimeColumn get recordedAt => dateTime()();
}

@DataClassName('RunningRouteRow')
@TableIndex(name: 'idx_running_routes_deleted_at', columns: {#deletedAt})
class RunningRoutes extends Table with SyncableTable {
  TextColumn get name => text().withLength(min: 1, max: 180)();
  TextColumn get description => text().withDefault(const Constant(''))();
  RealColumn get distanceMeters => real().withDefault(const Constant(0.0))();
  RealColumn get elevationGainMeters =>
      real().withDefault(const Constant(0.0))();
  TextColumn get pointsJson => text().withDefault(const Constant('[]'))();
  TextColumn get notes => text().withDefault(const Constant(''))();
}

@DataClassName('TrainingPlanRow')
@TableIndex(name: 'idx_training_plans_status', columns: {#status})
@TableIndex(name: 'idx_training_plans_deleted_at', columns: {#deletedAt})
class TrainingPlans extends Table with SyncableTable {
  TextColumn get name => text().withLength(min: 1, max: 200)();
  TextColumn get goalType => text()();
  TextColumn get currentPhase =>
      text().withDefault(const Constant('initial_assessment'))();
  TextColumn get startDate => text().withLength(min: 10, max: 10)();
  TextColumn get targetDate => text().nullable()();
  IntColumn get weeklyDays => integer().withDefault(const Constant(3))();
  RealColumn get baselineWeeklyKm => real().withDefault(const Constant(0.0))();
  RealColumn get baselineLongestRunKm =>
      real().withDefault(const Constant(0.0))();

  /// `active`, `paused`, `completed`.
  TextColumn get status => text().withDefault(const Constant('active'))();
  TextColumn get notes => text().withDefault(const Constant(''))();
}

@DataClassName('PlannedWorkoutRow')
@TableIndex(name: 'idx_planned_workouts_plan', columns: {#planId})
@TableIndex(name: 'idx_planned_workouts_date', columns: {#scheduledDate})
@TableIndex(name: 'idx_planned_workouts_deleted_at', columns: {#deletedAt})
class PlannedWorkouts extends Table with SyncableTable {
  TextColumn get planId => text().references(TrainingPlans, #id)();
  TextColumn get scheduledDate => text().withLength(min: 10, max: 10)();
  IntColumn get weekNumber => integer().withDefault(const Constant(1))();
  TextColumn get phase => text().withDefault(const Constant('foundation'))();
  TextColumn get sessionType => text()();
  TextColumn get title => text().withLength(min: 1, max: 200)();
  TextColumn get objective => text().withDefault(const Constant(''))();
  TextColumn get warmup => text().withDefault(const Constant(''))();
  TextColumn get mainSet => text().withDefault(const Constant(''))();
  TextColumn get cooldown => text().withDefault(const Constant(''))();
  TextColumn get targetIntensity => text().withDefault(const Constant('Easy'))();
  IntColumn get estimatedDurationMinutes =>
      integer().withDefault(const Constant(30))();
  RealColumn get estimatedDistanceKm =>
      real().withDefault(const Constant(0.0))();
  TextColumn get instructions => text().withDefault(const Constant(''))();
  TextColumn get recoveryGuidance => text().withDefault(const Constant(''))();

  /// `planned`, `completed`, `skipped`, `rescheduled`.
  TextColumn get status => text().withDefault(const Constant('planned'))();
  TextColumn get completedActivityId => text().nullable()();
}

@DataClassName('TrainingFeedbackRow')
@TableIndex(name: 'idx_training_feedbacks_act', columns: {#activityId})
@TableIndex(name: 'idx_training_feedbacks_deleted_at', columns: {#deletedAt})
class TrainingFeedbacks extends Table with SyncableTable {
  TextColumn get activityId => text().references(FitnessActivities, #id)();
  TextColumn get plannedWorkoutId => text().nullable()();
  IntColumn get rpe => integer().withDefault(const Constant(5))();
  IntColumn get fatigue => integer().withDefault(const Constant(3))();
  IntColumn get muscleSoreness => integer().withDefault(const Constant(2))();
  IntColumn get sleepQuality => integer().withDefault(const Constant(3))();

  /// `easier`, `expected`, `harder`.
  TextColumn get perceivedDifficulty =>
      text().withDefault(const Constant('expected'))();
  BoolColumn get painReported => boolean().withDefault(const Constant(false))();
  BoolColumn get illnessReported =>
      boolean().withDefault(const Constant(false))();
  TextColumn get recommendation => text().withDefault(const Constant(''))();
  TextColumn get notes => text().withDefault(const Constant(''))();
  DateTimeColumn get recordedAt => dateTime()();
}

@DataClassName('PersonalRecordRow')
@TableIndex(name: 'idx_personal_records_dist', columns: {#distanceKey})
@TableIndex(name: 'idx_personal_records_deleted_at', columns: {#deletedAt})
class PersonalRecords extends Table with SyncableTable {
  TextColumn get distanceKey => text()();
  RealColumn get distanceMeters => real()();
  IntColumn get timeSeconds => integer()();
  RealColumn get paceSecPerKm => real()();

  /// `official_race`, `training`, `estimated`.
  TextColumn get recordType =>
      text().withDefault(const Constant('training'))();
  TextColumn get activityId => text().nullable()();
  DateTimeColumn get achievedAt => dateTime()();
}

@DataClassName('ExerciseRow')
@TableIndex(name: 'idx_exercises_cat', columns: {#category})
@TableIndex(name: 'idx_exercises_deleted_at', columns: {#deletedAt})
class Exercises extends Table with SyncableTable {
  TextColumn get name => text().withLength(min: 1, max: 160)();

  /// `upper_body`, `lower_body`, `core`, `full_body`, `calisthenics`,
  /// `functional`, `mobility`.
  TextColumn get category => text()();
  TextColumn get instructions => text().withDefault(const Constant(''))();
  BoolColumn get isCustom => boolean().withDefault(const Constant(false))();
}

@DataClassName('WorkoutTemplateRow')
@TableIndex(name: 'idx_workout_templates_deleted_at', columns: {#deletedAt})
class WorkoutTemplates extends Table with SyncableTable {
  TextColumn get name => text().withLength(min: 1, max: 160)();
  TextColumn get category => text().withDefault(const Constant('strength'))();
  TextColumn get description => text().withDefault(const Constant(''))();
  TextColumn get exercisesJson => text().withDefault(const Constant('[]'))();
}

@DataClassName('ExerciseSetRow')
@TableIndex(name: 'idx_exercise_sets_act', columns: {#activityId})
@TableIndex(name: 'idx_exercise_sets_deleted_at', columns: {#deletedAt})
class ExerciseSets extends Table with SyncableTable {
  TextColumn get activityId => text().references(FitnessActivities, #id)();
  TextColumn get exerciseId => text().nullable().references(Exercises, #id)();
  TextColumn get exerciseName => text()();
  IntColumn get setNumber => integer().withDefault(const Constant(1))();
  IntColumn get reps => integer().withDefault(const Constant(0))();
  RealColumn get weightKg => real().withDefault(const Constant(0.0))();
  IntColumn get restSeconds => integer().withDefault(const Constant(60))();
  IntColumn get durationSeconds => integer().withDefault(const Constant(0))();
}

@DataClassName('BodyMetricRow')
@TableIndex(name: 'idx_body_metrics_at', columns: {#recordedAt})
@TableIndex(name: 'idx_body_metrics_deleted_at', columns: {#deletedAt})
class BodyMetrics extends Table with SyncableTable {
  DateTimeColumn get recordedAt => dateTime()();
  RealColumn get weightKg => real().nullable()();
  RealColumn get heightCm => real().nullable()();
  RealColumn get waistCm => real().nullable()();
  IntColumn get restingHeartRate => integer().nullable()();
  RealColumn get bodyFatPercent => real().nullable()();
  IntColumn get bloodPressureSystolic => integer().nullable()();
  IntColumn get bloodPressureDiastolic => integer().nullable()();
  TextColumn get customLabel => text().nullable()();
  RealColumn get customValue => real().nullable()();
  TextColumn get notes => text().withDefault(const Constant(''))();
}

@DataClassName('RecoveryEntryRow')
@TableIndex(name: 'idx_recovery_entries_date', columns: {#recordedDate})
@TableIndex(name: 'idx_recovery_entries_deleted_at', columns: {#deletedAt})
class RecoveryEntries extends Table with SyncableTable {
  TextColumn get recordedDate => text().withLength(min: 10, max: 10)();
  RealColumn get sleepHours => real().withDefault(const Constant(7.5))();
  IntColumn get sleepQuality => integer().withDefault(const Constant(3))();
  IntColumn get fatigue => integer().withDefault(const Constant(2))();
  IntColumn get muscleSoreness => integer().withDefault(const Constant(2))();
  IntColumn get restingHeartRate => integer().nullable()();
  TextColumn get notes => text().withDefault(const Constant(''))();
}

@DataClassName('FitnessGoalRow')
@TableIndex(name: 'idx_fitness_goals_deleted_at', columns: {#deletedAt})
class FitnessGoals extends Table with SyncableTable {
  TextColumn get title => text().withLength(min: 1, max: 200)();

  /// `running`, `strength`, `mobility`, `consistency`.
  TextColumn get category => text().withDefault(const Constant('running'))();
  RealColumn get targetValue => real().withDefault(const Constant(0.0))();
  RealColumn get currentValue => real().withDefault(const Constant(0.0))();
  TextColumn get unit => text().withDefault(const Constant('km'))();
  DateTimeColumn get targetDate => dateTime().nullable()();

  /// `active`, `completed`, `paused`.
  TextColumn get status => text().withDefault(const Constant('active'))();
}
