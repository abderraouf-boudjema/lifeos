import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lifeos/core/database/app_database.dart';
import 'package:lifeos/core/utils/id_generator.dart';

void main() {
  late AppDatabase db;
  const ids = UuidV4Generator();

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  test('schema v11 initializes all 70 tables empty', () async {
    final summary = await db.loadSummary();

    expect(summary.schemaVersion, 11);
    expect(summary.tableCounts.length, 70);
    expect(summary.totalRecords, 0);
    expect(
      summary.tableCounts.keys,
      containsAll(<String>[
        'life_areas',
        'goals',
        'goal_metrics',
        'goal_versions',
        'goal_change_requests',
        'projects',
        'tasks',
        'habits',
        'habit_logs',
        'calendar_events',
        'study_subjects',
        'study_sessions',
        'study_pauses',
        'study_preferences',
        'study_forest_trees',
        'audio_favorites',
        'audio_playback_history',
        'audio_preferences',
        'monthly_reviews',
        'audit_logs',
        'sync_outbox',
        'prayer_logs',
        'prayer_settings',
        'academic_subjects',
        'academic_resources',
        'study_plans',
        'academic_notes',
        'academic_note_links',
        'quran_progress',
        'quran_revision_logs',
        'quran_targets',
        'quran_reading_logs',
        'quran_sessions',
        'quran_revision_history',
        'quran_preferences',
        'health_appointments',
        'health_medications',
        'health_records',
        'health_tasks',
      ]),
    );
  });

  test(
    'foreign keys are enforced and soft-deleted operational rows are excluded',
    () async {
      final now = DateTime.now().toUtc();
      final areaId = ids.nextId();
      final goalId = ids.nextId();
      final taskId = ids.nextId();

      await db
          .into(db.lifeAreas)
          .insert(
            LifeAreasCompanion.insert(
              id: areaId,
              name: 'Career & Engineering',
              createdAt: now,
              updatedAt: now,
            ),
          );

      await db
          .into(db.goals)
          .insert(
            GoalsCompanion.insert(
              id: goalId,
              lifeAreaId: Value(areaId),
              title: 'Master Linux and Cybersecurity fundamentals',
              createdAt: now,
              updatedAt: now,
            ),
          );

      await db
          .into(db.tasks)
          .insert(
            TasksCompanion.insert(
              id: taskId,
              goalId: Value(goalId),
              title: 'Set up SSH hardening lab',
              createdAt: now,
              updatedAt: now,
            ),
          );

      // Invalid FK must fail because PRAGMA foreign_keys = ON.
      await expectLater(
        () => db
            .into(db.goals)
            .insert(
              GoalsCompanion.insert(
                id: ids.nextId(),
                lifeAreaId: const Value('missing-life-area-id'),
                title: 'Invalid goal',
                createdAt: now,
                updatedAt: now,
              ),
            ),
        throwsA(isA<Exception>()),
      );

      var summary = await db.loadSummary();
      expect(summary.tableCounts['life_areas'], 1);
      expect(summary.tableCounts['goals'], 1);
      expect(summary.tableCounts['tasks'], 1);
      expect(summary.totalRecords, 3);

      // Operational tasks remain freely soft-deletable and are excluded from summary.
      await (db.update(db.tasks)..where((t) => t.id.equals(taskId))).write(
        TasksCompanion(deletedAt: Value(now), updatedAt: Value(now)),
      );

      summary = await db.loadSummary();
      expect(summary.tableCounts['tasks'], 0);
      expect(summary.totalRecords, 2);
    },
  );
}
