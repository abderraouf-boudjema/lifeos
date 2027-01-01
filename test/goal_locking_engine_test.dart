import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lifeos/core/database/app_database.dart';
import 'package:lifeos/core/utils/clock.dart';
import 'package:lifeos/core/utils/id_generator.dart';
import 'package:lifeos/features/goals/data/drift_goals_repository.dart';
import 'package:lifeos/features/goals/domain/entities/goal_enums.dart';
import 'package:lifeos/features/goals/domain/entities/strategic_goal.dart';
import 'package:lifeos/features/goals/domain/exceptions/goal_locking_exception.dart';
import 'package:lifeos/features/goals/domain/services/goal_locking_engine.dart';

class _FakeClock implements Clock {
  _FakeClock(this._current);

  DateTime _current;

  void advance(Duration delta) {
    _current = _current.add(delta);
  }

  @override
  DateTime nowUtc() => _current.toUtc();
}

void main() {
  late AppDatabase db;
  late DriftGoalsRepository repository;
  late _FakeClock clock;
  late GoalLockingEngine engine;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repository = DriftGoalsRepository(db);
    clock = _FakeClock(DateTime.utc(2026, 12, 31, 9));
    engine = GoalLockingEngine(
      repository: repository,
      idGenerator: const UuidV4Generator(),
      clock: clock,
    );
  });

  tearDown(() async {
    await db.close();
  });

  test('creating a goal records v1 snapshot and audit log', () async {
    final goal = await engine.createGoal(
      title: 'Prepare for physics degree in Germany or Austria',
      rationale: 'Long-term academic direction',
    );

    expect(goal.currentVersion, 1);
    expect(goal.isLocked, isTrue);
    expect(goal.status, GoalStatus.active);

    final versions = await repository.watchGoalVersions(goal.id).first;
    expect(versions, hasLength(1));
    expect(versions.first.versionNumber, 1);
    expect(versions.first.isEmergency, isFalse);

    final logs = await repository.watchAuditLogs().first;
    expect(logs.any((l) => l.action == 'goal_created'), isTrue);
  });

  test(
    'SQLite triggers block direct edits, hard deletes, and log tampering',
    () async {
      final goal = await engine.createGoal(title: 'Initial locked goal');

      // Direct UPDATE without version bump must fail inside SQLite.
      await expectLater(
        () => (db.update(db.goals)..where((g) => g.id.equals(goal.id))).write(
          GoalsCompanion(
            title: const Value('Impulsive rewrite'),
            updatedAt: Value(clock.nowUtc()),
          ),
        ),
        throwsA(
          predicate((e) => e.toString().contains('Strategic goal is locked')),
        ),
      );

      // Direct soft-delete without version bump must also fail inside SQLite.
      await expectLater(
        () => (db.update(db.goals)..where((g) => g.id.equals(goal.id))).write(
          GoalsCompanion(
            deletedAt: Value(clock.nowUtc()),
            updatedAt: Value(clock.nowUtc()),
          ),
        ),
        throwsA(isA<Exception>()),
      );

      // Hard DELETE on goals must fail.
      await expectLater(
        () => (db.delete(db.goals)..where((g) => g.id.equals(goal.id))).go(),
        throwsA(isA<Exception>()),
      );

      // Goal versions are append-only.
      final versions = await repository.watchGoalVersions(goal.id).first;
      await expectLater(
        () =>
            (db.update(
              db.goalVersions,
            )..where((v) => v.id.equals(versions.first.id))).write(
              const GoalVersionsCompanion(changeReason: Value('tampered')),
            ),
        throwsA(isA<Exception>()),
      );
      await expectLater(
        () => (db.delete(
          db.goalVersions,
        )..where((v) => v.id.equals(versions.first.id))).go(),
        throwsA(isA<Exception>()),
      );

      // Audit logs are append-only.
      final logs = await repository.watchAuditLogs().first;
      await expectLater(
        () =>
            (db.update(db.auditLogs)..where((l) => l.id.equals(logs.first.id)))
                .write(const AuditLogsCompanion(reason: Value('tampered'))),
        throwsA(isA<Exception>()),
      );
      await expectLater(
        () => (db.delete(
          db.auditLogs,
        )..where((l) => l.id.equals(logs.first.id))).go(),
        throwsA(isA<Exception>()),
      );

      // Direct modification helper always throws domain exception.
      expect(
        engine.rejectDirectModification,
        throwsA(isA<GoalLockedException>()),
      );
    },
  );

  test(
    'change request lifecycle enforces monthly review and keeps rejections',
    () async {
      final goal = await engine.createGoal(
        title: 'Finish home cyber lab documentation',
        description: 'Original scope',
      );

      // Empty patch or short reason rejected.
      await expectLater(
        () => engine.submitChangeRequest(
          goalId: goal.id,
          patch: const GoalChangePatch(),
          reason: 'Valid long reason for testing',
        ),
        throwsA(isA<InvalidChangeRequestException>()),
      );
      await expectLater(
        () => engine.submitChangeRequest(
          goalId: goal.id,
          patch: const GoalChangePatch(title: 'New title'),
          reason: 'too short',
        ),
        throwsA(isA<InvalidChangeRequestException>()),
      );

      // Submit valid pending request: goal remains unchanged at v1.
      final request = await engine.submitChangeRequest(
        goalId: goal.id,
        patch: const GoalChangePatch(
          title: 'Finish core home cyber lab milestones',
          description: 'Narrowed to core milestones only',
        ),
        reason: 'Align scope with realistic job-search schedule.',
      );
      expect(request.status, ChangeRequestStatus.pending);
      expect((await repository.getGoalById(goal.id))!.currentVersion, 1);

      // Approving outside monthly review must throw.
      await expectLater(
        () => engine.reviewChangeRequest(
          requestId: request.id,
          approve: true,
          reviewNote: 'Trying to approve early',
          isMonthlyReviewSession: false,
        ),
        throwsA(isA<MonthlyReviewRequiredException>()),
      );

      // Rejecting records rejection without changing goal.
      clock.advance(const Duration(days: 5));
      await engine.reviewChangeRequest(
        requestId: request.id,
        approve: false,
        reviewNote: 'Keep original scope for now.',
        isMonthlyReviewSession: true,
      );
      final rejected = await repository.getChangeRequestById(request.id);
      expect(rejected!.status, ChangeRequestStatus.rejected);
      expect((await repository.getGoalById(goal.id))!.currentVersion, 1);

      // Second request approved during monthly review -> v2 created atomically.
      clock.advance(const Duration(days: 25));
      final secondRequest = await engine.submitChangeRequest(
        goalId: goal.id,
        patch: const GoalChangePatch(
          title: 'Publish home cyber lab portfolio milestones',
        ),
        reason: 'Confirmed after a full month of progress review.',
      );
      final newVersion = await engine.reviewChangeRequest(
        requestId: secondRequest.id,
        approve: true,
        reviewNote: 'Approved in January monthly review.',
        isMonthlyReviewSession: true,
      );

      expect(newVersion, isNotNull);
      expect(newVersion!.versionNumber, 2);
      expect(newVersion.isEmergency, isFalse);

      final updatedGoal = await repository.getGoalById(goal.id);
      expect(updatedGoal!.title, 'Publish home cyber lab portfolio milestones');
      expect(updatedGoal.currentVersion, 2);

      final approvedReq = await repository.getChangeRequestById(
        secondRequest.id,
      );
      expect(approvedReq!.status, ChangeRequestStatus.approved);
      expect(approvedReq.resultingVersionId, newVersion.id);

      final versions = await repository.watchGoalVersions(goal.id).first;
      expect(versions.map((v) => v.versionNumber), [2, 1]);

      final logs = await repository.watchAuditLogs().first;
      expect(
        logs.map((l) => l.action),
        containsAll(<String>[
          'goal_created',
          'change_request_submitted',
          'change_request_rejected',
          'change_request_approved',
          'goal_version_created',
        ]),
      );
    },
  );

  test(
    'emergency path applies immediately with documentation and audit log',
    () async {
      final goal = await engine.createGoal(
        title: 'Daily intensive study block',
        rationale: 'Exam prep',
      );

      await expectLater(
        () => engine.applyEmergencyChange(
          goalId: goal.id,
          category: EmergencyCategory.healthMedical,
          patch: const GoalChangePatch(status: GoalStatus.paused),
          justification: 'sick',
        ),
        throwsA(isA<EmergencyJustificationRequiredException>()),
      );

      clock.advance(const Duration(hours: 2));
      final version = await engine.applyEmergencyChange(
        goalId: goal.id,
        category: EmergencyCategory.healthMedical,
        patch: const GoalChangePatch(status: GoalStatus.paused),
        justification:
            'Pausing immediately due to doctor-recommended recovery.',
      );

      expect(version.versionNumber, 2);
      expect(version.isEmergency, isTrue);

      final updated = await repository.getGoalById(goal.id);
      expect(updated!.status, GoalStatus.paused);
      expect(updated.currentVersion, 2);

      final requests = await repository
          .watchChangeRequests(goalId: goal.id)
          .first;
      expect(requests, hasLength(1));
      expect(requests.first.isEmergency, isTrue);
      expect(requests.first.status, ChangeRequestStatus.emergencyApplied);
      expect(requests.first.emergencyCategory, EmergencyCategory.healthMedical);

      final logs = await repository.watchAuditLogs().first;
      expect(
        logs.any(
          (l) => l.action == 'emergency_change_applied' && l.isEmergency,
        ),
        isTrue,
      );
    },
  );

  test(
    'metric progress updates work without altering locked goal definition',
    () async {
      final goal = await engine.createGoal(title: 'Complete Linux study plan');
      final metric = await repository.addGoalMetric(
        id: const UuidV4Generator().nextId(),
        goalId: goal.id,
        name: 'Chapters completed',
        unit: 'chapters',
        targetValue: 10,
        now: clock.nowUtc(),
      );

      await repository.recordMetricProgress(
        metricId: metric.id,
        currentValue: 4,
        now: clock.nowUtc(),
      );

      final metrics = await repository.watchGoalMetrics(goal.id).first;
      expect(metrics.single.currentValue, 4);
      expect(metrics.single.progressFraction, closeTo(0.4, 0.001));
      expect((await repository.getGoalById(goal.id))!.currentVersion, 1);
    },
  );
}
