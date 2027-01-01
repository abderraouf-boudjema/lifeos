import 'package:drift/drift.dart';

import 'operations_tables.dart';
import 'study_center_tables.dart';
import 'table_mixins.dart';

/// Quick Capture Inbox items (ideas, tasks, notes, links, reminders, research).
@DataClassName('QuickCaptureItemRow')
@TableIndex(name: 'idx_quick_capture_status', columns: {#triageStatus})
@TableIndex(name: 'idx_quick_capture_type', columns: {#captureType})
@TableIndex(name: 'idx_quick_capture_deleted_at', columns: {#deletedAt})
class QuickCaptureItems extends Table with SyncableTable {
  TextColumn get title => text().withLength(min: 1, max: 240)();
  TextColumn get content => text().withDefault(const Constant(''))();

  /// `idea`, `task`, `note`, `link`, `reminder`, `research`, `review`.
  TextColumn get captureType => text().withDefault(const Constant('idea'))();
  TextColumn get sourceUrl => text().nullable()();
  TextColumn get tagsJson => text().withDefault(const Constant('[]'))();

  /// `inbox`, `processed`, `archived`.
  TextColumn get triageStatus => text().withDefault(const Constant('inbox'))();
  TextColumn get promotedEntityType => text().nullable()();
  TextColumn get promotedEntityId => text().nullable()();
}

/// Persisted customizable dashboard layouts (contexts like Study, Daily, Review).
@DataClassName('DashboardLayoutRow')
@TableIndex(name: 'idx_dashboard_layouts_default', columns: {#isDefault})
@TableIndex(name: 'idx_dashboard_layouts_deleted_at', columns: {#deletedAt})
class DashboardLayouts extends Table with SyncableTable {
  TextColumn get name => text().withLength(min: 1, max: 120)();
  BoolColumn get isDefault => boolean().withDefault(const Constant(false))();
  TextColumn get layoutJson => text().withDefault(const Constant('[]'))();
}

/// Knowledge World: Top-level academic domains (e.g. Mathematics, Physics).
@DataClassName('StudyWorldRow')
@TableIndex(name: 'idx_study_worlds_deleted_at', columns: {#deletedAt})
class StudyWorlds extends Table with SyncableTable {
  TextColumn get name => text().withLength(min: 1, max: 140)();
  TextColumn get description => text().withDefault(const Constant(''))();
  TextColumn get colorHex => text().withDefault(const Constant('#6E72EE'))();
  TextColumn get iconName => text().withDefault(const Constant('compass'))();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
}

/// Knowledge World Regions (e.g. Algebra, Calculus, Quantum Mechanics).
@DataClassName('StudyRegionRow')
@TableIndex(name: 'idx_study_regions_world_id', columns: {#worldId})
@TableIndex(name: 'idx_study_regions_deleted_at', columns: {#deletedAt})
class StudyRegions extends Table with SyncableTable {
  TextColumn get worldId => text().references(StudyWorlds, #id)();
  TextColumn get name => text().withLength(min: 1, max: 140)();
  TextColumn get description => text().withDefault(const Constant(''))();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
  TextColumn get unlockPrerequisiteTopicId => text().nullable()();
}

/// Knowledge World Topics & Subtopics with evidence-based mastery state.
@DataClassName('StudyTopicRow')
@TableIndex(name: 'idx_study_topics_subject_id', columns: {#subjectId})
@TableIndex(name: 'idx_study_topics_region_id', columns: {#regionId})
@TableIndex(name: 'idx_study_topics_mastery', columns: {#masteryState})
@TableIndex(name: 'idx_study_topics_deleted_at', columns: {#deletedAt})
class StudyTopics extends Table with SyncableTable {
  TextColumn get subjectId =>
      text().nullable().references(StudySubjects, #id)();
  TextColumn get regionId =>
      text().nullable().references(StudyRegions, #id)();
  TextColumn get parentTopicId => text().nullable()();
  TextColumn get title => text().withLength(min: 1, max: 200)();
  TextColumn get description => text().withDefault(const Constant(''))();

  /// `not_started`, `learning`, `practicing`, `reviewing`, `mastered`.
  TextColumn get masteryState =>
      text().withDefault(const Constant('not_started'))();
  IntColumn get exercisesSolved => integer().withDefault(const Constant(0))();
  IntColumn get revisionCount => integer().withDefault(const Constant(0))();
  RealColumn get masteryScore => real().withDefault(const Constant(0.0))();
  DateTimeColumn get lastStudiedAt => dateTime().nullable()();
  DateTimeColumn get nextRevisionAt => dateTime().nullable()();
  TextColumn get prerequisiteIdsJson =>
      text().withDefault(const Constant('[]'))();
  TextColumn get linkedNoteIdsJson =>
      text().withDefault(const Constant('[]'))();
  TextColumn get linkedResourceIdsJson =>
      text().withDefault(const Constant('[]'))();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
}

/// Evidence-based mastery assessments (exercises, exams, revisions).
@DataClassName('MasteryRecordRow')
@TableIndex(name: 'idx_mastery_records_topic_id', columns: {#topicId})
@TableIndex(name: 'idx_mastery_records_deleted_at', columns: {#deletedAt})
class MasteryRecords extends Table with SyncableTable {
  TextColumn get topicId => text().references(StudyTopics, #id)();
  TextColumn get sessionId =>
      text().nullable().references(StudySessions, #id)();

  /// `exercise_set`, `revision`, `exam`, `reading`, `project_milestone`.
  TextColumn get evidenceType =>
      text().withDefault(const Constant('exercise_set'))();
  IntColumn get exercisesAttempted =>
      integer().withDefault(const Constant(0))();
  IntColumn get exercisesCorrect => integer().withDefault(const Constant(0))();
  RealColumn get score => real().withDefault(const Constant(0.0))();
  TextColumn get notes => text().withDefault(const Constant(''))();
  DateTimeColumn get recordedAt => dateTime()();
}

/// Study goals linked to subjects or topics.
@DataClassName('StudyGoalRow')
@TableIndex(name: 'idx_study_goals_subject_id', columns: {#subjectId})
@TableIndex(name: 'idx_study_goals_deleted_at', columns: {#deletedAt})
class StudyGoals extends Table with SyncableTable {
  TextColumn get subjectId =>
      text().nullable().references(StudySubjects, #id)();
  TextColumn get topicId => text().nullable().references(StudyTopics, #id)();
  TextColumn get title => text().withLength(min: 1, max: 200)();
  IntColumn get targetMinutes => integer().withDefault(const Constant(0))();
  IntColumn get targetExercises => integer().withDefault(const Constant(0))();
  DateTimeColumn get targetDate => dateTime().nullable()();

  /// `active`, `completed`, `paused`.
  TextColumn get status => text().withDefault(const Constant('active'))();
}

/// Idempotent Learning Engine event log.
@DataClassName('StudyEventRow')
@TableIndex(name: 'idx_study_events_type', columns: {#eventType})
@TableIndex(name: 'idx_study_events_idem', columns: {#idempotencyKey}, unique: true)
@TableIndex(name: 'idx_study_events_deleted_at', columns: {#deletedAt})
class StudyEvents extends Table with SyncableTable {
  TextColumn get eventType => text()();
  TextColumn get idempotencyKey => text()();
  TextColumn get payloadJson => text().withDefault(const Constant('{}'))();
  IntColumn get xpAwarded => integer().withDefault(const Constant(0))();
  DateTimeColumn get processedAt => dateTime()();
}

/// Auditable XP transaction ledger.
@DataClassName('XpLedgerRow')
@TableIndex(name: 'idx_xp_ledger_event_id', columns: {#eventId})
@TableIndex(name: 'idx_xp_ledger_subject_id', columns: {#subjectId})
@TableIndex(name: 'idx_xp_ledger_deleted_at', columns: {#deletedAt})
class XpLedger extends Table with SyncableTable {
  TextColumn get eventId => text().references(StudyEvents, #id)();
  TextColumn get sourceType => text()();
  TextColumn get sourceId => text()();
  TextColumn get subjectId =>
      text().nullable().references(StudySubjects, #id)();
  IntColumn get amount => integer()();
  TextColumn get reason => text()();
  DateTimeColumn get awardedAt => dateTime()();
}

/// Persisted unlocked achievements.
@DataClassName('UserAchievementRow')
@TableIndex(name: 'idx_user_achievements_key', columns: {#achievementKey}, unique: true)
@TableIndex(name: 'idx_user_achievements_deleted_at', columns: {#deletedAt})
class UserAchievements extends Table with SyncableTable {
  TextColumn get achievementKey => text()();
  TextColumn get title => text()();
  TextColumn get category => text()();
  TextColumn get description => text()();
  IntColumn get xpReward => integer().withDefault(const Constant(0))();
  DateTimeColumn get unlockedAt => dateTime()();
  TextColumn get eventId => text().nullable().references(StudyEvents, #id)();
}

/// Deterministic growth event log for Study Garden trees.
@DataClassName('TreeGrowthEventRow')
@TableIndex(name: 'idx_tree_growth_events_tree_id', columns: {#treeId})
@TableIndex(name: 'idx_tree_growth_events_deleted_at', columns: {#deletedAt})
class TreeGrowthEvents extends Table with SyncableTable {
  TextColumn get treeId => text().references(StudyForestTrees, #id)();
  TextColumn get eventId => text().nullable().references(StudyEvents, #id)();
  TextColumn get sessionId =>
      text().nullable().references(StudySessions, #id)();
  RealColumn get growthDelta => real()();
  IntColumn get xpDelta => integer().withDefault(const Constant(0))();
  TextColumn get reason => text()();
  DateTimeColumn get recordedAt => dateTime()();
}

/// Conceptual relations powering Constellation & cross-module linking.
@DataClassName('KnowledgeRelationRow')
@TableIndex(name: 'idx_knowledge_relations_source', columns: {#sourceType, #sourceId})
@TableIndex(name: 'idx_knowledge_relations_target', columns: {#targetType, #targetId})
@TableIndex(name: 'idx_knowledge_relations_deleted_at', columns: {#deletedAt})
class KnowledgeRelations extends Table with SyncableTable {
  /// `topic`, `note`, `resource`, `project`.
  TextColumn get sourceType => text()();
  TextColumn get sourceId => text()();

  /// `topic`, `note`, `resource`, `project`.
  TextColumn get targetType => text()();
  TextColumn get targetId => text()();

  /// `prerequisite`, `related`, `supports`, `applied_in`, `part_of`.
  TextColumn get relationType => text().withDefault(const Constant('related'))();
  RealColumn get strength => real().withDefault(const Constant(1.0))();
  TextColumn get notes => text().withDefault(const Constant(''))();
}

/// Virtual Study Space items & achievement-unlocked environment elements.
@DataClassName('StudySpaceItemRow')
@TableIndex(name: 'idx_study_space_items_key', columns: {#itemKey}, unique: true)
@TableIndex(name: 'idx_study_space_items_deleted_at', columns: {#deletedAt})
class StudySpaceItems extends Table with SyncableTable {
  TextColumn get itemKey => text()();
  TextColumn get name => text()();

  /// `desk`, `bookshelf`, `window`, `plant`, `instrument`, `blackboard`,
  /// `telescope`, `starmap`, `trophy`, `decoration`.
  TextColumn get category => text()();
  BoolColumn get isUnlocked => boolean().withDefault(const Constant(false))();
  BoolColumn get isPlaced => boolean().withDefault(const Constant(false))();
  RealColumn get posX => real().withDefault(const Constant(0.5))();
  RealColumn get posY => real().withDefault(const Constant(0.5))();
  TextColumn get unlockedByAchievementKey => text().nullable()();
  DateTimeColumn get unlockedAt => dateTime().nullable()();
}

/// Project milestones with deadlines and linked notes/resources.
@DataClassName('ProjectMilestoneRow')
@TableIndex(name: 'idx_project_milestones_project', columns: {#projectId})
@TableIndex(name: 'idx_project_milestones_deleted_at', columns: {#deletedAt})
class ProjectMilestones extends Table with SyncableTable {
  TextColumn get projectId => text().references(Projects, #id)();
  TextColumn get title => text().withLength(min: 1, max: 200)();
  TextColumn get description => text().withDefault(const Constant(''))();
  DateTimeColumn get dueDate => dateTime().nullable()();
  BoolColumn get isCompleted => boolean().withDefault(const Constant(false))();
  DateTimeColumn get completedAt => dateTime().nullable()();
  TextColumn get linkedNoteId => text().nullable()();
  TextColumn get linkedResourceId => text().nullable()();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
}

/// Backup history metadata for Local and GitHub encrypted backups.
@DataClassName('BackupRecordRow')
@TableIndex(name: 'idx_backup_records_dest', columns: {#destination})
@TableIndex(name: 'idx_backup_records_deleted_at', columns: {#deletedAt})
class BackupRecords extends Table with SyncableTable {
  /// `local`, `github`.
  TextColumn get destination => text()();
  TextColumn get repository => text().nullable()();
  TextColumn get fileName => text()();
  IntColumn get sizeBytes => integer().withDefault(const Constant(0))();
  TextColumn get checksumSha256 => text().withDefault(const Constant(''))();
  BoolColumn get isEncrypted => boolean().withDefault(const Constant(true))();

  /// `success`, `failed`, `verified`.
  TextColumn get status => text().withDefault(const Constant('success'))();
  TextColumn get errorMessage => text().nullable()();
  DateTimeColumn get createdAtUtc => dateTime()();
}

/// Unified Notification Center entries.
@DataClassName('AppNotificationRow')
@TableIndex(name: 'idx_app_notifications_read', columns: {#isRead})
@TableIndex(name: 'idx_app_notifications_deleted_at', columns: {#deletedAt})
class AppNotifications extends Table with SyncableTable {
  /// `task`, `deadline`, `event`, `study`, `revision`, `prayer`, `backup`, `sync`.
  TextColumn get category => text()();
  TextColumn get title => text()();
  TextColumn get body => text().withDefault(const Constant(''))();
  TextColumn get routePath => text().nullable()();
  BoolColumn get isRead => boolean().withDefault(const Constant(false))();
  BoolColumn get isDismissed => boolean().withDefault(const Constant(false))();
  DateTimeColumn get triggeredAt => dateTime()();
}
