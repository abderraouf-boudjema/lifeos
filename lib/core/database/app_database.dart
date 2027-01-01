import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import 'tables/tables.dart';

part 'app_database.g.dart';

/// Snapshot of local database health and row counts for diagnostics.
class DatabaseSummary {
  const DatabaseSummary({
    required this.schemaVersion,
    required this.tableCounts,
  });

  final int schemaVersion;
  final Map<String, int> tableCounts;

  int get totalRecords =>
      tableCounts.values.fold<int>(0, (sum, count) => sum + count);
}

/// Core SQLite database powered by Drift (offline-first, local storage).
///
/// Current schema version: 7.
/// - v1: Normalized tables with UUID v4 PKs, UTC timestamps, soft deletes,
///   and sync metadata reserved for Phase 6.
/// - v2: SQLite triggers enforcing Goal Locking and append-only immutability
///   for `goal_versions` and `audit_logs`.
/// - v3: Private local `prayer_logs` and `prayer_settings` tables.
/// - v4: Academic, Quran, and private local-only Health tables.
/// - v5: Study Center (`study_subjects`, `study_pauses`, `study_preferences`,
///   and additive timestamp-tracking columns on `study_sessions`).
/// - v6: Obsidian/Zettelkasten Academic Vault (`academic_notes`,
///   `academic_note_links`).
/// - v7: Ambient Audio (`audio_favorites`, `audio_playback_history`,
///   `audio_preferences`).
/// - v8: Quran Intelligence & Dynamic Memorization (`quran_sessions`,
///   `quran_revision_history`, `quran_preferences`, plus additive mastery &
///   adaptive scheduling columns on `quran_progress`).
/// - v9: Persistent Study Forest GLB trees (`study_forest_trees`) linking
///   real exported `.glb` assets to active, interrupted, and completed study
///   sessions.
@DriftDatabase(
  tables: [
    LifeAreas,
    Goals,
    GoalMetrics,
    GoalVersions,
    GoalChangeRequests,
    Projects,
    Tasks,
    Habits,
    HabitLogs,
    CalendarEvents,
    StudySubjects,
    StudySessions,
    StudyPauses,
    StudyPreferences,
    StudyForestTrees,
    AudioFavorites,
    AudioPlaybackHistory,
    AudioPreferences,
    MonthlyReviews,
    AuditLogs,
    SyncOutbox,
    PrayerLogs,
    PrayerSettings,
    AcademicSubjects,
    AcademicResources,
    StudyPlans,
    AcademicNotes,
    AcademicNoteLinks,
    QuranProgress,
    QuranRevisionLogs,
    QuranTargets,
    QuranReadingLogs,
    QuranSessions,
    QuranRevisionHistory,
    QuranPreferences,
    HealthAppointments,
    HealthMedications,
    HealthRecords,
    HealthTasks,
    QuickCaptureItems,
    DashboardLayouts,
    StudyWorlds,
    StudyRegions,
    StudyTopics,
    MasteryRecords,
    StudyGoals,
    StudyEvents,
    XpLedger,
    UserAchievements,
    TreeGrowthEvents,
    KnowledgeRelations,
    StudySpaceItems,
    ProjectMilestones,
    BackupRecords,
    AppNotifications,
    FitnessActivities,
    RunningActivities,
    RunningSplits,
    GpsPoints,
    RunningRoutes,
    TrainingPlans,
    PlannedWorkouts,
    TrainingFeedbacks,
    PersonalRecords,
    Exercises,
    WorkoutTemplates,
    ExerciseSets,
    BodyMetrics,
    RecoveryEntries,
    FitnessGoals,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor]) : super(executor ?? _openConnection());

  @override
  int get schemaVersion => 11;

  /// Adds [column] to [table] only when it is not already present.
  ///
  /// The shipped database may already contain columns from a newer schema
  /// version while `user_version` still lags behind (for example an in-place
  /// upgrade that was interrupted mid-flight). `Migrator.addColumn` issues a
  /// plain `ALTER TABLE ... ADD COLUMN` which fails with "duplicate column
  /// name" when the column already exists, so these steps must be idempotent
  /// to converge to the current schema without destroying existing user data.
  Future<void> addColumnIfMissing(
    Migrator m,
    TableInfo table,
    GeneratedColumn column,
  ) async {
    final existing = await m.database.customSelect(
      "PRAGMA table_info('${table.actualTableName}')",
    ).get();
    final hasColumn =
        existing.any((row) => row.read<String>('name') == column.name);
    if (!hasColumn) {
      await m.addColumn(table, column);
    }
  }

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (Migrator m) async {
      await m.createAll();
      await installGoalLockingTriggers();
    },
    onUpgrade: (Migrator m, int from, int to) async {
      // Explicit incremental migrations; never silently drop user data.
      if (from < 2) {
        await installGoalLockingTriggers();
      }
      if (from < 3) {
        await m.createTable(prayerLogs);
        await m.createTable(prayerSettings);
      }
      if (from < 4) {
        await m.createTable(academicSubjects);
        await m.createTable(academicResources);
        await m.createTable(studyPlans);
        await m.createTable(quranProgress);
        await m.createTable(quranRevisionLogs);
        await m.createTable(quranTargets);
        await m.createTable(quranReadingLogs);
        await m.createTable(healthAppointments);
        await m.createTable(healthMedications);
        await m.createTable(healthRecords);
        await m.createTable(healthTasks);
      }
      if (from < 5) {
        await m.createTable(studySubjects);
        await addColumnIfMissing(m, studySessions, studySessions.subjectId);
        await addColumnIfMissing(m, studySessions, studySessions.timerMode);
        await addColumnIfMissing(m, studySessions, studySessions.status);
        await addColumnIfMissing(
          m,
          studySessions,
          studySessions.actualStudySeconds,
        );
        await addColumnIfMissing(m, studySessions, studySessions.breakSeconds);
        await addColumnIfMissing(
          m,
          studySessions,
          studySessions.pomodoroRound,
        );
        await addColumnIfMissing(
          m,
          studySessions,
          studySessions.completedRounds,
        );
        await addColumnIfMissing(
          m,
          studySessions,
          studySessions.phaseStartedAt,
        );
        await addColumnIfMissing(
          m,
          studySessions,
          studySessions.plannedPhaseSeconds,
        );
        await m.createTable(studyPauses);
        await m.createTable(studyPreferences);
        await customStatement(
          'CREATE INDEX IF NOT EXISTS idx_study_sessions_status '
          'ON study_sessions (status)',
        );
        await customStatement(
          'CREATE INDEX IF NOT EXISTS idx_study_sessions_subject_id '
          'ON study_sessions (subject_id)',
        );
        // Backfill actualStudySeconds from legacy durationMinutes safely.
        await customStatement(
          'UPDATE study_sessions '
          'SET actual_study_seconds = duration_minutes * 60 '
          'WHERE actual_study_seconds = 0 AND duration_minutes > 0',
        );
      }
      if (from < 6) {
        await m.createTable(academicNotes);
        await m.createTable(academicNoteLinks);
      }
      if (from < 7) {
        await m.createTable(audioFavorites);
        await m.createTable(audioPlaybackHistory);
        await m.createTable(audioPreferences);
      }
      if (from < 8) {
        await addColumnIfMissing(m, quranProgress, quranProgress.masteryLevel);
        await addColumnIfMissing(m, quranProgress, quranProgress.edition);
        await addColumnIfMissing(m, quranProgress, quranProgress.startedAt);
        await addColumnIfMissing(m, quranProgress, quranProgress.completedAt);
        await addColumnIfMissing(m, quranProgress, quranProgress.nextRevisionAt);
        await addColumnIfMissing(m, quranProgress, quranProgress.intervalDays);
        await addColumnIfMissing(m, quranProgress, quranProgress.revisionCount);
        await m.createTable(quranSessions);
        await m.createTable(quranRevisionHistory);
        await m.createTable(quranPreferences);
        // Backfill mastery_level & timestamps cleanly from existing records.
        await customStatement(
          'UPDATE quran_progress SET '
          'mastery_level = CASE status '
          "  WHEN 'memorized' THEN 'memorized' "
          "  WHEN 'needs_revision' THEN 'needs_reinforcement' "
          "  ELSE 'learning' END, "
          'started_at = created_at, '
          "completed_at = CASE WHEN status = 'memorized' THEN updated_at ELSE NULL END",
        );
      }
      if (from < 9) {
        await m.createTable(studyForestTrees);
        await customStatement(
          'CREATE INDEX IF NOT EXISTS idx_study_forest_trees_session_id '
          'ON study_forest_trees (study_session_id)',
        );
        await customStatement(
          'CREATE INDEX IF NOT EXISTS idx_study_forest_trees_status '
          'ON study_forest_trees (completion_status)',
        );
        // Backfill existing study sessions into study_forest_trees so
        // completed/interrupted history appears immediately with deterministic
        // exported GLB tree asset IDs.
        await customStatement('''
          INSERT OR IGNORE INTO study_forest_trees (
            id, tree_asset_id, study_session_id, growth_progress,
            completion_status, subject, session_duration, creation_date,
            created_at, updated_at, sync_status
          )
          SELECT
            'tree-' || id,
            CASE (ABS(LENGTH(id) + COALESCE(actual_study_seconds, 0)) % 6)
              WHEN 0 THEN 'oak_spring'
              WHEN 1 THEN 'pine_night'
              WHEN 2 THEN 'cypress_spring'
              WHEN 3 THEN 'willow_night'
              WHEN 4 THEN 'oak_autumn'
              ELSE 'oak_blossom'
            END,
            id,
            MIN(1.0, MAX(0.06, 0.08 + 0.92 * MIN(1.0, CAST(CASE WHEN actual_study_seconds > 0 THEN actual_study_seconds ELSE duration_minutes * 60 END AS REAL) / 7200.0))),
            CASE status
              WHEN 'completed' THEN 'completed'
              WHEN 'running' THEN 'active'
              WHEN 'paused' THEN 'interrupted'
              WHEN 'break_short' THEN 'active'
              WHEN 'break_long' THEN 'active'
              ELSE 'interrupted'
            END,
            COALESCE(NULLIF(TRIM(subject), ''), 'General'),
            CASE WHEN actual_study_seconds > 0 THEN actual_study_seconds ELSE duration_minutes * 60 END,
            started_at,
            created_at,
            updated_at,
            'pending'
          FROM study_sessions
          WHERE deleted_at IS NULL
        ''');
      }
      if (from < 10) {
        await addColumnIfMissing(m, studySessions, studySessions.topicId);
        await addColumnIfMissing(m, studySessions, studySessions.resourceId);
        await addColumnIfMissing(m, studySessions, studySessions.taskId);
        await addColumnIfMissing(m, studySessions, studySessions.sessionType);
        await addColumnIfMissing(
          m,
          studySessions,
          studySessions.targetDurationMinutes,
        );
        await addColumnIfMissing(
          m,
          studySessions,
          studySessions.exercisesSolved,
        );
        await addColumnIfMissing(m, studySessions, studySessions.pagesRead);
        await addColumnIfMissing(
          m,
          studySessions,
          studySessions.concentrationRating,
        );
        await addColumnIfMissing(
          m,
          studySessions,
          studySessions.distractionCount,
        );
        await addColumnIfMissing(
          m,
          studySessions,
          studySessions.focusEnvironment,
        );
        await addColumnIfMissing(
          m,
          studySessions,
          studySessions.selectedTreeSpecies,
        );

        await addColumnIfMissing(
          m,
          academicResources,
          academicResources.author,
        );
        await addColumnIfMissing(
          m,
          academicResources,
          academicResources.category,
        );
        await addColumnIfMissing(
          m,
          academicResources,
          academicResources.coverColorHex,
        );
        await addColumnIfMissing(
          m,
          academicResources,
          academicResources.totalChapters,
        );
        await addColumnIfMissing(
          m,
          academicResources,
          academicResources.completedChapters,
        );
        await addColumnIfMissing(
          m,
          academicResources,
          academicResources.totalPages,
        );
        await addColumnIfMissing(
          m,
          academicResources,
          academicResources.currentPage,
        );
        await addColumnIfMissing(
          m,
          academicResources,
          academicResources.readingProgress,
        );
        await addColumnIfMissing(
          m,
          academicResources,
          academicResources.projectId,
        );
        await addColumnIfMissing(
          m,
          academicResources,
          academicResources.studySubjectId,
        );
        await addColumnIfMissing(
          m,
          academicResources,
          academicResources.linkedTopicIds,
        );
        await addColumnIfMissing(
          m,
          academicResources,
          academicResources.linkedNoteIds,
        );

        await m.createTable(quickCaptureItems);
        await m.createTable(dashboardLayouts);
        await m.createTable(studyWorlds);
        await m.createTable(studyRegions);
        await m.createTable(studyTopics);
        await m.createTable(masteryRecords);
        await m.createTable(studyGoals);
        await m.createTable(studyEvents);
        await m.createTable(xpLedger);
        await m.createTable(userAchievements);
        await m.createTable(treeGrowthEvents);
        await m.createTable(knowledgeRelations);
        await m.createTable(studySpaceItems);
        await m.createTable(projectMilestones);
        await m.createTable(backupRecords);
        await m.createTable(appNotifications);
      }
      if (from < 11) {
        await m.createTable(fitnessActivities);
        await m.createTable(runningActivities);
        await m.createTable(runningSplits);
        await m.createTable(gpsPoints);
        await m.createTable(runningRoutes);
        await m.createTable(trainingPlans);
        await m.createTable(plannedWorkouts);
        await m.createTable(trainingFeedbacks);
        await m.createTable(personalRecords);
        await m.createTable(exercises);
        await m.createTable(workoutTemplates);
        await m.createTable(exerciseSets);
        await m.createTable(bodyMetrics);
        await m.createTable(recoveryEntries);
        await m.createTable(fitnessGoals);
      }
    },
    beforeOpen: (OpeningDetails details) async {
      // Enforce relational integrity on every connection.
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );

  /// Database-level defense-in-depth enforcing the Goal Locking Engine even
  /// if raw SQL attempts to bypass repository or domain service guards.
  Future<void> installGoalLockingTriggers() async {
    await customStatement('''
      CREATE TRIGGER IF NOT EXISTS trg_goals_lock_update
      BEFORE UPDATE ON goals
      WHEN OLD.is_locked = 1
        AND NEW.current_version != OLD.current_version + 1
        AND (
          NEW.title != OLD.title
          OR NEW.description != OLD.description
          OR NEW.rationale != OLD.rationale
          OR NEW.target_date IS NOT OLD.target_date
          OR NEW.life_area_id IS NOT OLD.life_area_id
          OR NEW.status != OLD.status
          OR NEW.is_locked != OLD.is_locked
          OR NEW.deleted_at IS NOT OLD.deleted_at
        )
      BEGIN
        SELECT RAISE(
          ABORT,
          'Strategic goal is locked: submit a change request or documented emergency exception.'
        );
      END;
    ''');

    await customStatement('''
      CREATE TRIGGER IF NOT EXISTS trg_goals_no_hard_delete
      BEFORE DELETE ON goals
      BEGIN
        SELECT RAISE(
          ABORT,
          'Strategic goals cannot be hard-deleted; archive via change request.'
        );
      END;
    ''');

    await customStatement('''
      CREATE TRIGGER IF NOT EXISTS trg_goal_versions_no_update
      BEFORE UPDATE ON goal_versions
      BEGIN
        SELECT RAISE(
          ABORT,
          'Goal version history is append-only and immutable.'
        );
      END;
    ''');

    await customStatement('''
      CREATE TRIGGER IF NOT EXISTS trg_goal_versions_no_delete
      BEFORE DELETE ON goal_versions
      BEGIN
        SELECT RAISE(
          ABORT,
          'Goal version history is append-only and immutable.'
        );
      END;
    ''');

    await customStatement('''
      CREATE TRIGGER IF NOT EXISTS trg_audit_logs_no_update
      BEFORE UPDATE ON audit_logs
      BEGIN
        SELECT RAISE(
          ABORT,
          'Audit logs are append-only and immutable.'
        );
      END;
    ''');

    await customStatement('''
      CREATE TRIGGER IF NOT EXISTS trg_audit_logs_no_delete
      BEFORE DELETE ON audit_logs
      BEGIN
        SELECT RAISE(
          ABORT,
          'Audit logs are append-only and immutable.'
        );
      END;
    ''');
  }

  /// Used exclusively inside atomic backup-restore transactions before
  /// immediately calling [installGoalLockingTriggers].
  Future<void> dropGoalLockingTriggersForRestore() async {
    await customStatement('DROP TRIGGER IF EXISTS trg_goals_lock_update');
    await customStatement('DROP TRIGGER IF EXISTS trg_goals_no_hard_delete');
    await customStatement('DROP TRIGGER IF EXISTS trg_goal_versions_no_update');
    await customStatement('DROP TRIGGER IF EXISTS trg_goal_versions_no_delete');
    await customStatement('DROP TRIGGER IF EXISTS trg_audit_logs_no_update');
    await customStatement('DROP TRIGGER IF EXISTS trg_audit_logs_no_delete');
  }

  /// Queries live row counts across all schema tables (excluding soft-deleted
  /// rows where applicable).
  Future<DatabaseSummary> loadSummary() async {
    final tables = <String, String>{
      'life_areas': 'life_areas',
      'goals': 'goals',
      'goal_metrics': 'goal_metrics',
      'goal_versions': 'goal_versions',
      'goal_change_requests': 'goal_change_requests',
      'projects': 'projects',
      'tasks': 'tasks',
      'habits': 'habits',
      'habit_logs': 'habit_logs',
      'calendar_events': 'calendar_events',
      'study_subjects': 'study_subjects',
      'study_sessions': 'study_sessions',
      'study_pauses': 'study_pauses',
      'study_preferences': 'study_preferences',
      'study_forest_trees': 'study_forest_trees',
      'audio_favorites': 'audio_favorites',
      'audio_playback_history': 'audio_playback_history',
      'audio_preferences': 'audio_preferences',
      'monthly_reviews': 'monthly_reviews',
      'audit_logs': 'audit_logs',
      'sync_outbox': 'sync_outbox',
      'prayer_logs': 'prayer_logs',
      'prayer_settings': 'prayer_settings',
      'academic_subjects': 'academic_subjects',
      'academic_resources': 'academic_resources',
      'study_plans': 'study_plans',
      'academic_notes': 'academic_notes',
      'academic_note_links': 'academic_note_links',
      'quran_progress': 'quran_progress',
      'quran_revision_logs': 'quran_revision_logs',
      'quran_targets': 'quran_targets',
      'quran_reading_logs': 'quran_reading_logs',
      'quran_sessions': 'quran_sessions',
      'quran_revision_history': 'quran_revision_history',
      'quran_preferences': 'quran_preferences',
      'health_appointments': 'health_appointments',
      'health_medications': 'health_medications',
      'health_records': 'health_records',
      'health_tasks': 'health_tasks',
      'quick_capture_items': 'quick_capture_items',
      'dashboard_layouts': 'dashboard_layouts',
      'study_worlds': 'study_worlds',
      'study_regions': 'study_regions',
      'study_topics': 'study_topics',
      'mastery_records': 'mastery_records',
      'study_goals': 'study_goals',
      'study_events': 'study_events',
      'xp_ledger': 'xp_ledger',
      'user_achievements': 'user_achievements',
      'tree_growth_events': 'tree_growth_events',
      'knowledge_relations': 'knowledge_relations',
      'study_space_items': 'study_space_items',
      'project_milestones': 'project_milestones',
      'backup_records': 'backup_records',
      'app_notifications': 'app_notifications',
      'fitness_activities': 'fitness_activities',
      'running_activities': 'running_activities',
      'running_splits': 'running_splits',
      'gps_points': 'gps_points',
      'running_routes': 'running_routes',
      'training_plans': 'training_plans',
      'planned_workouts': 'planned_workouts',
      'training_feedbacks': 'training_feedbacks',
      'personal_records': 'personal_records',
      'exercises': 'exercises',
      'workout_templates': 'workout_templates',
      'exercise_sets': 'exercise_sets',
      'body_metrics': 'body_metrics',
      'recovery_entries': 'recovery_entries',
      'fitness_goals': 'fitness_goals',
    };

    final counts = <String, int>{};
    for (final entry in tables.entries) {
      final row = await customSelect(
        'SELECT COUNT(*) AS row_count FROM ${entry.value} '
        'WHERE deleted_at IS NULL',
      ).getSingle();
      counts[entry.key] = row.read<int>('row_count');
    }

    return DatabaseSummary(schemaVersion: schemaVersion, tableCounts: counts);
  }

  static QueryExecutor _openConnection() {
    return driftDatabase(
      name: 'lifeos_db',
      web: DriftWebOptions(
        sqlite3Wasm: Uri.parse('sqlite3.wasm'),
        driftWorker: Uri.parse('drift_worker.js'),
      ),
    );
  }
}
