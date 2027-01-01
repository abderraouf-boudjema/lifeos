import 'package:drift/drift.dart';

import 'goals_tables.dart';
import 'life_areas_table.dart';
import 'study_center_tables.dart';
import 'table_mixins.dart';

/// Projects link operational tasks and work streams to strategic goals.
@DataClassName('ProjectRow')
@TableIndex(name: 'idx_projects_goal_id', columns: {#goalId})
@TableIndex(name: 'idx_projects_status', columns: {#status})
@TableIndex(name: 'idx_projects_deleted_at', columns: {#deletedAt})
class Projects extends Table with SyncableTable {
  TextColumn get goalId => text().nullable().references(Goals, #id)();
  TextColumn get lifeAreaId => text().nullable().references(LifeAreas, #id)();
  TextColumn get name => text().withLength(min: 1, max: 180)();
  TextColumn get description => text().withDefault(const Constant(''))();

  /// `active`, `on_hold`, `completed`, `archived`.
  TextColumn get status => text().withDefault(const Constant('active'))();
  DateTimeColumn get targetDate => dateTime().nullable()();
}

/// Flexible everyday tasks that remain freely editable at any time.
@DataClassName('TaskRow')
@TableIndex(name: 'idx_tasks_goal_id', columns: {#goalId})
@TableIndex(name: 'idx_tasks_project_id', columns: {#projectId})
@TableIndex(name: 'idx_tasks_due_at', columns: {#dueAt})
@TableIndex(name: 'idx_tasks_status', columns: {#status})
@TableIndex(name: 'idx_tasks_deleted_at', columns: {#deletedAt})
class Tasks extends Table with SyncableTable {
  TextColumn get goalId => text().nullable().references(Goals, #id)();
  TextColumn get projectId => text().nullable().references(Projects, #id)();
  TextColumn get title => text().withLength(min: 1, max: 240)();
  TextColumn get notes => text().withDefault(const Constant(''))();

  /// `low`, `medium`, `high`, `urgent`.
  TextColumn get priority => text().withDefault(const Constant('medium'))();

  /// `todo`, `in_progress`, `completed`, `postponed`, `cancelled`.
  TextColumn get status => text().withDefault(const Constant('todo'))();
  DateTimeColumn get dueAt => dateTime().nullable()();
  DateTimeColumn get completedAt => dateTime().nullable()();
  IntColumn get postponedCount => integer().withDefault(const Constant(0))();

  /// Optional recurrence rule (e.g. `daily`, `weekly`, or RRULE string).
  TextColumn get recurrenceRule => text().nullable()();
}

/// Recurring habits that remain adjustable without modifying strategic goals.
@DataClassName('HabitRow')
@TableIndex(name: 'idx_habits_goal_id', columns: {#goalId})
@TableIndex(name: 'idx_habits_deleted_at', columns: {#deletedAt})
class Habits extends Table with SyncableTable {
  TextColumn get goalId => text().nullable().references(Goals, #id)();
  TextColumn get lifeAreaId => text().nullable().references(LifeAreas, #id)();
  TextColumn get name => text().withLength(min: 1, max: 160)();
  TextColumn get description => text().withDefault(const Constant(''))();

  /// `daily`, `weekly`, `custom`.
  TextColumn get cadence => text().withDefault(const Constant('daily'))();
  IntColumn get targetPerPeriod => integer().withDefault(const Constant(1))();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
}

/// Individual completion records for habits.
@DataClassName('HabitLogRow')
@TableIndex(name: 'idx_habit_logs_habit_date', columns: {#habitId, #logDate})
@TableIndex(name: 'idx_habit_logs_deleted_at', columns: {#deletedAt})
class HabitLogs extends Table with SyncableTable {
  TextColumn get habitId => text().references(Habits, #id)();
  DateTimeColumn get logDate => dateTime()();
  BoolColumn get completed => boolean().withDefault(const Constant(true))();
  TextColumn get note => text().nullable()();
}

/// Scheduled events integrated with daily/weekly/monthly calendar views.
@DataClassName('CalendarEventRow')
@TableIndex(name: 'idx_calendar_events_start_at', columns: {#startAt})
@TableIndex(name: 'idx_calendar_events_deleted_at', columns: {#deletedAt})
class CalendarEvents extends Table with SyncableTable {
  TextColumn get goalId => text().nullable().references(Goals, #id)();
  TextColumn get taskId => text().nullable().references(Tasks, #id)();
  TextColumn get title => text().withLength(min: 1, max: 200)();
  TextColumn get description => text().withDefault(const Constant(''))();
  DateTimeColumn get startAt => dateTime()();
  DateTimeColumn get endAt => dateTime()();
  BoolColumn get isAllDay => boolean().withDefault(const Constant(false))();
  TextColumn get category => text().withDefault(const Constant('general'))();
  TextColumn get location => text().nullable()();
}

/// Logged and active study sessions used by Study Center and Academic module.
/// Timestamp-based tracking keeps active study seconds separate from breaks.
@DataClassName('StudySessionRow')
@TableIndex(name: 'idx_study_sessions_started_at', columns: {#startedAt})
@TableIndex(name: 'idx_study_sessions_status', columns: {#status})
@TableIndex(name: 'idx_study_sessions_subject_id', columns: {#subjectId})
@TableIndex(name: 'idx_study_sessions_deleted_at', columns: {#deletedAt})
class StudySessions extends Table with SyncableTable {
  TextColumn get goalId => text().nullable().references(Goals, #id)();
  TextColumn get projectId => text().nullable().references(Projects, #id)();
  TextColumn get subjectId =>
      text().nullable().references(StudySubjects, #id)();
  TextColumn get subject => text().withLength(min: 1, max: 160)();
  TextColumn get topic => text().withDefault(const Constant(''))();
  DateTimeColumn get startedAt => dateTime()();
  DateTimeColumn get endedAt => dateTime().nullable()();
  IntColumn get durationMinutes => integer().withDefault(const Constant(0))();
  TextColumn get notes => text().withDefault(const Constant(''))();

  // Study Center v5 fields (additive, preserves all legacy records).
  /// `free`, `pomodoro`.
  TextColumn get timerMode => text().withDefault(const Constant('free'))();

  /// `active`, `paused`, `break_short`, `break_long`, `completed`, `cancelled`.
  TextColumn get status => text().withDefault(const Constant('completed'))();
  IntColumn get actualStudySeconds =>
      integer().withDefault(const Constant(0))();
  IntColumn get breakSeconds => integer().withDefault(const Constant(0))();
  IntColumn get pomodoroRound => integer().withDefault(const Constant(0))();
  IntColumn get completedRounds => integer().withDefault(const Constant(0))();
  DateTimeColumn get phaseStartedAt => dateTime().nullable()();
  IntColumn get plannedPhaseSeconds =>
      integer().withDefault(const Constant(0))();

  // Learning Engine v10 fields (additive, preserves all legacy records).
  TextColumn get topicId => text().nullable()();
  TextColumn get resourceId => text().nullable()();
  TextColumn get taskId => text().nullable()();

  /// `deep_work`, `problem_solving`, `reading`, `revision`, `research`, `exam_mode`.
  TextColumn get sessionType =>
      text().withDefault(const Constant('deep_work'))();
  IntColumn get targetDurationMinutes =>
      integer().withDefault(const Constant(0))();
  IntColumn get exercisesSolved => integer().withDefault(const Constant(0))();
  IntColumn get pagesRead => integer().withDefault(const Constant(0))();
  IntColumn get concentrationRating =>
      integer().withDefault(const Constant(0))();
  IntColumn get distractionCount => integer().withDefault(const Constant(0))();
  TextColumn get focusEnvironment =>
      text().withDefault(const Constant('midnight'))();
  TextColumn get selectedTreeSpecies =>
      text().withDefault(const Constant('oak'))();
}
