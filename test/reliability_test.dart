import 'dart:convert';

import 'package:drift/drift.dart' show Value, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lifeos/core/database/app_database.dart';
import 'package:lifeos/core/services/backup_service.dart';
import 'package:lifeos/core/utils/clock.dart';
import 'package:lifeos/core/utils/id_generator.dart';
import 'package:lifeos/features/goals/data/drift_goals_repository.dart';
import 'package:lifeos/features/goals/domain/entities/goal_enums.dart';
import 'package:lifeos/features/goals/domain/entities/strategic_goal.dart';
import 'package:lifeos/features/goals/domain/services/goal_locking_engine.dart';
import 'package:lifeos/features/prayer/data/drift_prayer_repository.dart';
import 'package:lifeos/features/prayer/domain/prayer_models.dart';
import 'package:lifeos/features/reviews/data/monthly_reviews_repository.dart';
import 'package:lifeos/features/reviews/domain/monthly_review_item.dart';
import 'package:lifeos/features/tasks/data/drift_tasks_repository.dart';

class _FixedClock implements Clock {
  const _FixedClock(this._now);

  final DateTime _now;

  @override
  DateTime nowUtc() => _now;
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  const ids = UuidV4Generator();
  final now = DateTime.utc(2026, 12, 31, 12, 0);

  test(
    'monthly review approves pending requests with linked review ID',
    () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);

      final goalsRepo = DriftGoalsRepository(db);
      final reviewsRepo = DriftMonthlyReviewsRepository(db);
      final engine = GoalLockingEngine(
        repository: goalsRepo,
        idGenerator: ids,
        clock: _FixedClock(now),
      );

      final goal = await engine.createGoal(title: 'Complete Calculus Course');
      final request = await engine.submitChangeRequest(
        goalId: goal.id,
        patch: const GoalChangePatch(title: 'Complete Calculus & Linear Algebra'),
        reason: 'Expanding scope for the semester plan.',
      );

      final review = await reviewsRepo.openOrCreateReview(
        id: ids.nextId(),
        year: 2026,
        month: 12,
        now: now,
      );

      await engine.reviewChangeRequest(
        requestId: request.id,
        approve: true,
        reviewNote: 'Approved in December monthly review.',
        isMonthlyReviewSession: true,
        monthlyReviewId: review.id,
      );

      await reviewsRepo.saveReview(
        id: review.id,
        summary: 'Strong progress on core foundations.',
        nextMonthPriorities: const [
          'Finish core chapters',
          'Update portfolio project',
        ],
        status: MonthlyReviewStatus.completed,
        now: now,
      );

      final updatedGoal = await goalsRepo.getGoalById(goal.id);
      expect(updatedGoal!.currentVersion, 2);
      expect(updatedGoal.title, 'Complete Calculus & Linear Algebra');

      final decided = await goalsRepo.getChangeRequestById(request.id);
      expect(decided!.monthlyReviewId, review.id);
      expect(decided.status, ChangeRequestStatus.approved);

      final savedReview = (await reviewsRepo.watchReviews().first).single;
      expect(savedReview.status, MonthlyReviewStatus.completed);
      expect(savedReview.nextMonthPriorities, hasLength(2));
    },
  );

  test(
    'backup export and restore preserves data and locking triggers',
    () async {
      final sourceDb = AppDatabase(NativeDatabase.memory());
      addTearDown(sourceDb.close);

      final goalsRepo = DriftGoalsRepository(sourceDb);
      final engine = GoalLockingEngine(
        repository: goalsRepo,
        idGenerator: ids,
        clock: _FixedClock(now),
      );
      final tasksRepo = DriftTasksRepository(sourceDb);
      final prayerRepo = DriftPrayerRepository(sourceDb);

      final goal = await engine.createGoal(
        title: 'Build stable engineering career',
      );
      await tasksRepo.createTask(
        id: ids.nextId(),
        title: 'Apply to Linux sysadmin role',
        goalId: goal.id,
        now: now,
      );
      await prayerRepo.upsertPrayerLog(
        id: ids.nextId(),
        dateKey: '2026-12-31',
        prayerName: PrayerName.fajr,
        status: PrayerStatus.mosqueOnTime,
        now: now,
      );

      final exported = await BackupService(sourceDb).exportBackup(nowUtc: now);
      expect(exported.summary.schemaVersion, 10);
      expect(
        exported.summary.totalRows,
        5,
      ); // goal + v1 + audit + task + prayer

      // Restore into a populated database (testing trigger drop + reinstall).
      final targetDb = AppDatabase(NativeDatabase.memory());
      addTearDown(targetDb.close);
      final targetEngine = GoalLockingEngine(
        repository: DriftGoalsRepository(targetDb),
        idGenerator: ids,
        clock: _FixedClock(now),
      );
      await targetEngine.createGoal(title: 'Old goal to replace');

      final restored = await BackupService(
        targetDb,
      ).restoreBackup(exported.json);
      expect(restored.totalRows, 5);

      final targetGoals = await DriftGoalsRepository(
        targetDb,
      ).watchGoals().first;
      expect(targetGoals, hasLength(1));
      expect(targetGoals.single.title, 'Build stable engineering career');

      final targetTasks = await DriftTasksRepository(
        targetDb,
      ).watchTasks().first;
      expect(targetTasks.single.title, 'Apply to Linux sysadmin role');

      final targetPrayers = await DriftPrayerRepository(
        targetDb,
      ).watchLogsForDate('2026-12-31').first;
      expect(targetPrayers.single.status, PrayerStatus.mosqueOnTime);

      // Crucial: Goal Locking triggers MUST remain active after restore!
      await expectLater(
        () =>
            (targetDb.update(
              targetDb.goals,
            )..where((g) => g.id.equals(goal.id))).write(
              GoalsCompanion(
                title: const Value('Tampered after restore'),
                updatedAt: Value(now),
              ),
            ),
        throwsA(
          predicate((e) => e.toString().contains('Strategic goal is locked')),
        ),
      );
    },
  );

  test('backup restore rejects invalid or future-schema payloads', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final service = BackupService(db);

    await expectLater(
      () => service.restoreBackup('not valid json'),
      throwsA(isA<BackupException>()),
    );

    await expectLater(
      () => service.restoreBackup(
        jsonEncode({'format': 'other-app', 'schemaVersion': 4, 'tables': {}}),
      ),
      throwsA(isA<BackupException>()),
    );

    await expectLater(
      () => service.restoreBackup(
        jsonEncode({
          'format': BackupService.formatId,
          'schemaVersion': 99,
          'tables': {},
        }),
      ),
      throwsA(isA<BackupException>()),
    );

    // Reject unknown/tampered column names cleanly and leave DB intact.
    final engine = GoalLockingEngine(
      repository: DriftGoalsRepository(db),
      idGenerator: ids,
      clock: _FixedClock(now),
    );
    final goal = await engine.createGoal(title: 'Keep existing goal');

    await expectLater(
      () => service.restoreBackup(
        jsonEncode({
          'format': BackupService.formatId,
          'schemaVersion': 4,
          'tables': {
            'life_areas': [
              {'id) VALUES (1); --': 'bad'},
            ],
          },
        }),
      ),
      throwsA(isA<BackupException>()),
    );

    final goalsAfterFailure = await DriftGoalsRepository(db).watchGoals().first;
    expect(goalsAfterFailure.single.id, goal.id);
    // Goal locking triggers must still be active after a rolled-back restore.
    await expectLater(
      () => (db.update(db.goals)..where((g) => g.id.equals(goal.id))).write(
        GoalsCompanion(
          title: const Value('Tampered after failed restore'),
          updatedAt: Value(now),
        ),
      ),
      throwsA(
        predicate((e) => e.toString().contains('Strategic goal is locked')),
      ),
    );
  });
}
