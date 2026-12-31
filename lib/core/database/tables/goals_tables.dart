import 'package:drift/drift.dart';

import 'life_areas_table.dart';
import 'table_mixins.dart';

/// Long-term strategic commitments governed by the Goal Locking Engine.
///
/// Direct mutations outside approved change requests or documented emergency
/// paths are prohibited at the domain/repository layer (Phase 2).
@DataClassName('GoalRow')
@TableIndex(name: 'idx_goals_life_area_id', columns: {#lifeAreaId})
@TableIndex(name: 'idx_goals_status', columns: {#status})
@TableIndex(name: 'idx_goals_deleted_at', columns: {#deletedAt})
@TableIndex(name: 'idx_goals_owner_id', columns: {#ownerId})
class Goals extends Table with SyncableTable {
  TextColumn get lifeAreaId => text().nullable().references(LifeAreas, #id)();
  TextColumn get title => text().withLength(min: 1, max: 200)();
  TextColumn get description => text().withDefault(const Constant(''))();
  TextColumn get rationale => text().withDefault(const Constant(''))();
  DateTimeColumn get targetDate => dateTime().nullable()();

  /// Lifecycle status: `active`, `paused`, `completed`, `archived`.
  TextColumn get status => text().withDefault(const Constant('active'))();

  /// Monotonically incremented on every approved or emergency version change.
  IntColumn get currentVersion => integer().withDefault(const Constant(1))();

  /// Whether standard direct edits are blocked by the Goal Locking Engine.
  BoolColumn get isLocked => boolean().withDefault(const Constant(true))();
}

/// Measurable outcomes attached to a strategic goal.
@DataClassName('GoalMetricRow')
@TableIndex(name: 'idx_goal_metrics_goal_id', columns: {#goalId})
@TableIndex(name: 'idx_goal_metrics_deleted_at', columns: {#deletedAt})
class GoalMetrics extends Table with SyncableTable {
  TextColumn get goalId => text().references(Goals, #id)();
  TextColumn get name => text().withLength(min: 1, max: 160)();
  TextColumn get unit => text().withDefault(const Constant(''))();
  RealColumn get targetValue => real()();
  RealColumn get currentValue => real().withDefault(const Constant(0))();
}

/// Immutable version snapshots recorded whenever a strategic goal changes.
@DataClassName('GoalVersionRow')
@TableIndex(
  name: 'idx_goal_versions_goal_number',
  columns: {#goalId, #versionNumber},
  unique: true,
)
@TableIndex(name: 'idx_goal_versions_deleted_at', columns: {#deletedAt})
class GoalVersions extends Table with SyncableTable {
  TextColumn get goalId => text().references(Goals, #id)();
  IntColumn get versionNumber => integer()();
  TextColumn get snapshotJson => text()();
  TextColumn get changeReason => text()();
  TextColumn get changeRequestId => text().nullable()();
  BoolColumn get isEmergency => boolean().withDefault(const Constant(false))();
  DateTimeColumn get effectiveAt => dateTime()();
}

/// Formal requests to modify a locked strategic goal (or emergency overrides).
@DataClassName('GoalChangeRequestRow')
@TableIndex(name: 'idx_goal_change_requests_goal_id', columns: {#goalId})
@TableIndex(name: 'idx_goal_change_requests_status', columns: {#status})
@TableIndex(name: 'idx_goal_change_requests_deleted_at', columns: {#deletedAt})
class GoalChangeRequests extends Table with SyncableTable {
  TextColumn get goalId => text().references(Goals, #id)();

  /// JSON describing the proposed diff/fields for the goal.
  TextColumn get requestedChangeJson => text()();

  /// Required explanation of why the change is being requested.
  TextColumn get reason => text().withLength(min: 1)();

  DateTimeColumn get submittedAt => dateTime()();

  /// `pending`, `approved`, `rejected`, `emergency_applied`.
  TextColumn get status => text().withDefault(const Constant('pending'))();

  BoolColumn get isEmergency => boolean().withDefault(const Constant(false))();

  /// Nullable category: `health_medical`, `safety_emergency`, `serious_life_circumstance`.
  TextColumn get emergencyCategory => text().nullable()();

  TextColumn get monthlyReviewId => text().nullable()();
  TextColumn get resultingVersionId => text().nullable()();
  DateTimeColumn get reviewedAt => dateTime().nullable()();
  TextColumn get reviewNote => text().nullable()();
}
