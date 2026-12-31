import 'package:drift/drift.dart';

import 'goals_tables.dart';
import 'operations_tables.dart';
import 'table_mixins.dart';

/// Rich subjects owned by Study Center with visual identity and archiving.
/// Archived subjects remain linked to historical study sessions.
@DataClassName('StudySubjectRow')
@TableIndex(name: 'idx_study_subjects_archived', columns: {#isArchived})
@TableIndex(name: 'idx_study_subjects_deleted_at', columns: {#deletedAt})
class StudySubjects extends Table with SyncableTable {
  TextColumn get goalId => text().nullable().references(Goals, #id)();
  TextColumn get name => text().withLength(min: 1, max: 160)();
  TextColumn get code => text().nullable()();
  TextColumn get colorHex => text().withDefault(const Constant('#6E72EE'))();
  TextColumn get iconName => text().withDefault(const Constant('bookOpen'))();
  RealColumn get targetHours => real().withDefault(const Constant(0))();
  BoolColumn get isArchived => boolean().withDefault(const Constant(false))();
}

/// Exact pause and break intervals linked to a [StudySessions] record.
/// Used for timestamp-accurate study vs break calculations and recovery.
@DataClassName('StudyPauseRow')
@TableIndex(name: 'idx_study_pauses_session_id', columns: {#sessionId})
@TableIndex(name: 'idx_study_pauses_deleted_at', columns: {#deletedAt})
class StudyPauses extends Table with SyncableTable {
  TextColumn get sessionId => text().references(StudySessions, #id)();
  DateTimeColumn get pausedAt => dateTime()();
  DateTimeColumn get resumedAt => dateTime().nullable()();

  /// `manual`, `short_break`, `long_break`.
  TextColumn get pauseKind => text().withDefault(const Constant('manual'))();
}

/// Single-row persistent Study Center preferences (Pomodoro + Ambient Audio).
@DataClassName('StudyPreferencesRow')
@TableIndex(name: 'idx_study_preferences_deleted_at', columns: {#deletedAt})
class StudyPreferences extends Table with SyncableTable {
  IntColumn get pomodoroStudyMinutes =>
      integer().withDefault(const Constant(25))();
  IntColumn get pomodoroShortBreakMinutes =>
      integer().withDefault(const Constant(5))();
  IntColumn get pomodoroLongBreakMinutes =>
      integer().withDefault(const Constant(15))();
  IntColumn get pomodoroRoundsBeforeLongBreak =>
      integer().withDefault(const Constant(4))();

  /// `free`, `pomodoro`.
  TextColumn get defaultMode => text().withDefault(const Constant('free'))();
  TextColumn get lastSelectedSubjectId =>
      text().nullable().references(StudySubjects, #id)();

  /// `none`, `rain`, `forest_wind`, `brown_noise`, `soft_drone`.
  TextColumn get ambientPreset => text().withDefault(const Constant('none'))();
  RealColumn get ambientVolume => real().withDefault(const Constant(0.35))();
  BoolColumn get chimeEnabled => boolean().withDefault(const Constant(true))();
}

/// Persistent mapping between a real [StudySessions] record and its exported
/// `.glb` tree asset in `assets/models/trees/`, including saved growth state
/// for active, interrupted, and completed sessions.
@DataClassName('StudyForestTreeRow')
@TableIndex(
  name: 'idx_study_forest_trees_session_id',
  columns: {#studySessionId},
)
@TableIndex(
  name: 'idx_study_forest_trees_status',
  columns: {#completionStatus},
)
@TableIndex(name: 'idx_study_forest_trees_deleted_at', columns: {#deletedAt})
class StudyForestTrees extends Table with SyncableTable {
  TextColumn get treeAssetId => text()();
  TextColumn get studySessionId => text().references(StudySessions, #id)();
  RealColumn get growthProgress => real().withDefault(const Constant(0.05))();

  /// `active`, `interrupted`, or `completed`.
  TextColumn get completionStatus =>
      text().withDefault(const Constant('active'))();
  TextColumn get subject => text().withDefault(const Constant('General'))();
  IntColumn get sessionDuration => integer().withDefault(const Constant(0))();
  DateTimeColumn get creationDate => dateTime()();
}
