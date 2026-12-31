import 'dart:convert';

import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart';
import '../domain/entities/goal_enums.dart';
import '../domain/entities/life_area.dart';
import '../domain/entities/strategic_goal.dart';
import '../domain/repositories/goals_repository.dart';

class DriftGoalsRepository implements GoalsRepository {
  DriftGoalsRepository(this._db);

  final AppDatabase _db;

  // --- Life Areas ---

  @override
  Stream<List<LifeArea>> watchLifeAreas() {
    final query = _db.select(_db.lifeAreas)
      ..where((t) => t.deletedAt.isNull())
      ..orderBy([
        (t) => OrderingTerm.asc(t.sortOrder),
        (t) => OrderingTerm.asc(t.name),
      ]);
    return query.watch().map((rows) => rows.map(_mapLifeArea).toList());
  }

  @override
  Future<LifeArea> createLifeArea({
    required String id,
    required String name,
    String description = '',
    String? colorHex,
    int sortOrder = 0,
    required DateTime now,
  }) async {
    final utcNow = now.toUtc();
    final trimmedName = name.trim();
    final trimmedDesc = description.trim();
    await _db
        .into(_db.lifeAreas)
        .insert(
          LifeAreasCompanion.insert(
            id: id,
            name: trimmedName,
            description: Value(trimmedDesc),
            colorHex: Value(colorHex),
            sortOrder: Value(sortOrder),
            createdAt: utcNow,
            updatedAt: utcNow,
          ),
        );
    return LifeArea(
      id: id,
      name: trimmedName,
      description: trimmedDesc,
      colorHex: colorHex,
      sortOrder: sortOrder,
      createdAt: utcNow,
      updatedAt: utcNow,
    );
  }

  @override
  Future<void> updateLifeArea({
    required String id,
    required String name,
    String description = '',
    String? colorHex,
    int sortOrder = 0,
    required DateTime now,
  }) async {
    await (_db.update(_db.lifeAreas)..where((t) => t.id.equals(id))).write(
      LifeAreasCompanion(
        name: Value(name.trim()),
        description: Value(description.trim()),
        colorHex: Value(colorHex),
        sortOrder: Value(sortOrder),
        updatedAt: Value(now.toUtc()),
      ),
    );
  }

  @override
  Future<void> softDeleteLifeArea({
    required String id,
    required DateTime now,
  }) async {
    final utcNow = now.toUtc();
    await (_db.update(_db.lifeAreas)..where((t) => t.id.equals(id))).write(
      LifeAreasCompanion(deletedAt: Value(utcNow), updatedAt: Value(utcNow)),
    );
  }

  // --- Strategic Goals ---

  @override
  Stream<List<StrategicGoal>> watchGoals({
    String? lifeAreaId,
    GoalStatus? status,
  }) {
    final query = _db.select(_db.goals)
      ..where((t) {
        Expression<bool> predicate = t.deletedAt.isNull();
        if (lifeAreaId != null) {
          predicate = predicate & t.lifeAreaId.equals(lifeAreaId);
        }
        if (status != null) {
          predicate = predicate & t.status.equals(status.dbValue);
        }
        return predicate;
      })
      ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]);

    return query.watch().map((rows) => rows.map(_mapGoal).toList());
  }

  @override
  Stream<StrategicGoal?> watchGoalById(String goalId) {
    final query = _db.select(_db.goals)
      ..where((t) => t.id.equals(goalId) & t.deletedAt.isNull());
    return query.watchSingleOrNull().map(
      (row) => row == null ? null : _mapGoal(row),
    );
  }

  @override
  Future<StrategicGoal?> getGoalById(String goalId) async {
    final query = _db.select(_db.goals)
      ..where((t) => t.id.equals(goalId) & t.deletedAt.isNull());
    final row = await query.getSingleOrNull();
    return row == null ? null : _mapGoal(row);
  }

  @override
  Future<StrategicGoal> createStrategicGoal({
    required String id,
    required String initialVersionId,
    required String auditLogId,
    required String title,
    String description = '',
    String rationale = '',
    String? lifeAreaId,
    DateTime? targetDate,
    required DateTime now,
  }) async {
    final utcNow = now.toUtc();
    final utcTarget = targetDate?.toUtc();
    final goal = StrategicGoal(
      id: id,
      lifeAreaId: lifeAreaId,
      title: title,
      description: description,
      rationale: rationale,
      targetDate: utcTarget,
      status: GoalStatus.active,
      currentVersion: 1,
      isLocked: true,
      createdAt: utcNow,
      updatedAt: utcNow,
    );

    await _db.transaction(() async {
      await _db
          .into(_db.goals)
          .insert(
            GoalsCompanion.insert(
              id: goal.id,
              lifeAreaId: Value(goal.lifeAreaId),
              title: goal.title,
              description: Value(goal.description),
              rationale: Value(goal.rationale),
              targetDate: Value(goal.targetDate),
              status: Value(goal.status.dbValue),
              currentVersion: Value(goal.currentVersion),
              isLocked: Value(goal.isLocked),
              createdAt: utcNow,
              updatedAt: utcNow,
            ),
          );

      await _db
          .into(_db.goalVersions)
          .insert(
            GoalVersionsCompanion.insert(
              id: initialVersionId,
              goalId: goal.id,
              versionNumber: 1,
              snapshotJson: goal.toSnapshotJson(),
              changeReason: 'Initial strategic goal creation',
              isEmergency: const Value(false),
              effectiveAt: utcNow,
              createdAt: utcNow,
              updatedAt: utcNow,
            ),
          );

      await _db
          .into(_db.auditLogs)
          .insert(
            AuditLogsCompanion.insert(
              id: auditLogId,
              entityType: 'goal',
              entityId: goal.id,
              action: 'goal_created',
              payloadJson: Value(goal.toSnapshotJson()),
              reason: Value(
                goal.rationale.isEmpty ? 'Initial creation' : goal.rationale,
              ),
              isEmergency: const Value(false),
              occurredAt: utcNow,
              createdAt: utcNow,
              updatedAt: utcNow,
            ),
          );
    });

    return goal;
  }

  // --- Measurable Outcomes ---

  @override
  Stream<List<GoalMetric>> watchGoalMetrics(String goalId) {
    final query = _db.select(_db.goalMetrics)
      ..where((t) => t.goalId.equals(goalId) & t.deletedAt.isNull())
      ..orderBy([(t) => OrderingTerm.asc(t.createdAt)]);
    return query.watch().map((rows) => rows.map(_mapMetric).toList());
  }

  @override
  Future<GoalMetric> addGoalMetric({
    required String id,
    required String goalId,
    required String name,
    String unit = '',
    required double targetValue,
    double currentValue = 0,
    required DateTime now,
  }) async {
    final utcNow = now.toUtc();
    final trimmedName = name.trim();
    final trimmedUnit = unit.trim();
    await _db
        .into(_db.goalMetrics)
        .insert(
          GoalMetricsCompanion.insert(
            id: id,
            goalId: goalId,
            name: trimmedName,
            unit: Value(trimmedUnit),
            targetValue: targetValue,
            currentValue: Value(currentValue),
            createdAt: utcNow,
            updatedAt: utcNow,
          ),
        );
    return GoalMetric(
      id: id,
      goalId: goalId,
      name: trimmedName,
      unit: trimmedUnit,
      targetValue: targetValue,
      currentValue: currentValue,
      createdAt: utcNow,
      updatedAt: utcNow,
    );
  }

  @override
  Future<void> recordMetricProgress({
    required String metricId,
    required double currentValue,
    required DateTime now,
  }) async {
    await (_db.update(
      _db.goalMetrics,
    )..where((t) => t.id.equals(metricId))).write(
      GoalMetricsCompanion(
        currentValue: Value(currentValue),
        updatedAt: Value(now.toUtc()),
      ),
    );
  }

  // --- Version History & Audit Logs ---

  @override
  Stream<List<GoalVersion>> watchGoalVersions(String goalId) {
    final query = _db.select(_db.goalVersions)
      ..where((t) => t.goalId.equals(goalId) & t.deletedAt.isNull())
      ..orderBy([(t) => OrderingTerm.desc(t.versionNumber)]);
    return query.watch().map((rows) => rows.map(_mapVersion).toList());
  }

  @override
  Stream<List<AuditLogEntry>> watchAuditLogs({int limit = 100}) {
    final query = _db.select(_db.auditLogs)
      ..where((t) => t.deletedAt.isNull())
      ..orderBy([(t) => OrderingTerm.desc(t.occurredAt)])
      ..limit(limit);
    return query.watch().map((rows) => rows.map(_mapAuditLog).toList());
  }

  // --- Change Requests & Locked Mutation Transactions ---

  @override
  Stream<List<GoalChangeRequest>> watchChangeRequests({
    String? goalId,
    ChangeRequestStatus? status,
  }) {
    final query = _db.select(_db.goalChangeRequests)
      ..where((t) {
        Expression<bool> predicate = t.deletedAt.isNull();
        if (goalId != null) {
          predicate = predicate & t.goalId.equals(goalId);
        }
        if (status != null) {
          predicate = predicate & t.status.equals(status.dbValue);
        }
        return predicate;
      })
      ..orderBy([(t) => OrderingTerm.desc(t.submittedAt)]);

    return query.watch().map((rows) => rows.map(_mapChangeRequest).toList());
  }

  @override
  Future<GoalChangeRequest?> getChangeRequestById(String requestId) async {
    final query = _db.select(_db.goalChangeRequests)
      ..where((t) => t.id.equals(requestId) & t.deletedAt.isNull());
    final row = await query.getSingleOrNull();
    return row == null ? null : _mapChangeRequest(row);
  }

  @override
  Future<GoalChangeRequest> insertPendingChangeRequest({
    required String id,
    required String goalId,
    required GoalChangePatch patch,
    required String reason,
    required String auditLogId,
    required DateTime now,
  }) async {
    final utcNow = now.toUtc();
    final patchJson = patch.toJson();

    await _db.transaction(() async {
      await _db
          .into(_db.goalChangeRequests)
          .insert(
            GoalChangeRequestsCompanion.insert(
              id: id,
              goalId: goalId,
              requestedChangeJson: patchJson,
              reason: reason,
              submittedAt: utcNow,
              status: Value(ChangeRequestStatus.pending.dbValue),
              isEmergency: const Value(false),
              createdAt: utcNow,
              updatedAt: utcNow,
            ),
          );

      await _db
          .into(_db.auditLogs)
          .insert(
            AuditLogsCompanion.insert(
              id: auditLogId,
              entityType: 'goal_change_request',
              entityId: id,
              action: 'change_request_submitted',
              payloadJson: Value(
                jsonEncode(<String, Object?>{
                  'goalId': goalId,
                  'patch': patch.toJsonMap(),
                }),
              ),
              reason: Value(reason),
              isEmergency: const Value(false),
              occurredAt: utcNow,
              createdAt: utcNow,
              updatedAt: utcNow,
            ),
          );
    });

    return GoalChangeRequest(
      id: id,
      goalId: goalId,
      requestedChangeJson: patchJson,
      reason: reason,
      submittedAt: utcNow,
      status: ChangeRequestStatus.pending,
      isEmergency: false,
    );
  }

  @override
  Future<void> rejectChangeRequest({
    required String requestId,
    required String goalId,
    required String reviewNote,
    required String auditLogId,
    String? monthlyReviewId,
    required DateTime now,
  }) async {
    final utcNow = now.toUtc();
    await _db.transaction(() async {
      await (_db.update(
        _db.goalChangeRequests,
      )..where((t) => t.id.equals(requestId))).write(
        GoalChangeRequestsCompanion(
          status: Value(ChangeRequestStatus.rejected.dbValue),
          monthlyReviewId: Value(monthlyReviewId),
          reviewedAt: Value(utcNow),
          reviewNote: Value(reviewNote),
          updatedAt: Value(utcNow),
        ),
      );

      await _db
          .into(_db.auditLogs)
          .insert(
            AuditLogsCompanion.insert(
              id: auditLogId,
              entityType: 'goal_change_request',
              entityId: requestId,
              action: 'change_request_rejected',
              payloadJson: Value(
                jsonEncode(<String, Object?>{
                  'goalId': goalId,
                  'monthlyReviewId': monthlyReviewId,
                }),
              ),
              reason: Value(reviewNote),
              isEmergency: const Value(false),
              occurredAt: utcNow,
              createdAt: utcNow,
              updatedAt: utcNow,
            ),
          );
    });
  }

  @override
  Future<GoalVersion> approveChangeRequestAtomically({
    required String requestId,
    required StrategicGoal updatedGoal,
    required String versionId,
    required String changeReason,
    required String reviewNote,
    required String approvalAuditLogId,
    required String versionAuditLogId,
    String? monthlyReviewId,
    required DateTime now,
  }) async {
    final utcNow = now.toUtc();
    final snapshotJson = updatedGoal.toSnapshotJson();

    await _db.transaction(() async {
      await (_db.update(
        _db.goals,
      )..where((t) => t.id.equals(updatedGoal.id))).write(
        GoalsCompanion(
          lifeAreaId: Value(updatedGoal.lifeAreaId),
          title: Value(updatedGoal.title),
          description: Value(updatedGoal.description),
          rationale: Value(updatedGoal.rationale),
          targetDate: Value(updatedGoal.targetDate),
          status: Value(updatedGoal.status.dbValue),
          currentVersion: Value(updatedGoal.currentVersion),
          isLocked: Value(updatedGoal.isLocked),
          updatedAt: Value(utcNow),
        ),
      );

      await _db
          .into(_db.goalVersions)
          .insert(
            GoalVersionsCompanion.insert(
              id: versionId,
              goalId: updatedGoal.id,
              versionNumber: updatedGoal.currentVersion,
              snapshotJson: snapshotJson,
              changeReason: changeReason,
              changeRequestId: Value(requestId),
              isEmergency: const Value(false),
              effectiveAt: utcNow,
              createdAt: utcNow,
              updatedAt: utcNow,
            ),
          );

      await (_db.update(
        _db.goalChangeRequests,
      )..where((t) => t.id.equals(requestId))).write(
        GoalChangeRequestsCompanion(
          status: Value(ChangeRequestStatus.approved.dbValue),
          monthlyReviewId: Value(monthlyReviewId),
          resultingVersionId: Value(versionId),
          reviewedAt: Value(utcNow),
          reviewNote: Value(reviewNote),
          updatedAt: Value(utcNow),
        ),
      );

      await _db
          .into(_db.auditLogs)
          .insert(
            AuditLogsCompanion.insert(
              id: approvalAuditLogId,
              entityType: 'goal_change_request',
              entityId: requestId,
              action: 'change_request_approved',
              payloadJson: Value(
                jsonEncode(<String, Object?>{
                  'goalId': updatedGoal.id,
                  'versionNumber': updatedGoal.currentVersion,
                  'resultingVersionId': versionId,
                  'monthlyReviewId': monthlyReviewId,
                }),
              ),
              reason: Value(reviewNote),
              isEmergency: const Value(false),
              occurredAt: utcNow,
              createdAt: utcNow,
              updatedAt: utcNow,
            ),
          );

      await _db
          .into(_db.auditLogs)
          .insert(
            AuditLogsCompanion.insert(
              id: versionAuditLogId,
              entityType: 'goal',
              entityId: updatedGoal.id,
              action: 'goal_version_created',
              payloadJson: Value(snapshotJson),
              reason: Value(changeReason),
              isEmergency: const Value(false),
              occurredAt: utcNow,
              createdAt: utcNow,
              updatedAt: utcNow,
            ),
          );
    });

    return GoalVersion(
      id: versionId,
      goalId: updatedGoal.id,
      versionNumber: updatedGoal.currentVersion,
      snapshotJson: snapshotJson,
      changeReason: changeReason,
      changeRequestId: requestId,
      isEmergency: false,
      effectiveAt: utcNow,
    );
  }

  @override
  Future<GoalVersion> applyEmergencyChangeAtomically({
    required String requestId,
    required StrategicGoal updatedGoal,
    required GoalChangePatch patch,
    required EmergencyCategory category,
    required String justification,
    required String versionId,
    required String auditLogId,
    required DateTime now,
  }) async {
    final utcNow = now.toUtc();
    final snapshotJson = updatedGoal.toSnapshotJson();

    await _db.transaction(() async {
      await (_db.update(
        _db.goals,
      )..where((t) => t.id.equals(updatedGoal.id))).write(
        GoalsCompanion(
          lifeAreaId: Value(updatedGoal.lifeAreaId),
          title: Value(updatedGoal.title),
          description: Value(updatedGoal.description),
          rationale: Value(updatedGoal.rationale),
          targetDate: Value(updatedGoal.targetDate),
          status: Value(updatedGoal.status.dbValue),
          currentVersion: Value(updatedGoal.currentVersion),
          isLocked: Value(updatedGoal.isLocked),
          updatedAt: Value(utcNow),
        ),
      );

      await _db
          .into(_db.goalVersions)
          .insert(
            GoalVersionsCompanion.insert(
              id: versionId,
              goalId: updatedGoal.id,
              versionNumber: updatedGoal.currentVersion,
              snapshotJson: snapshotJson,
              changeReason: justification,
              changeRequestId: Value(requestId),
              isEmergency: const Value(true),
              effectiveAt: utcNow,
              createdAt: utcNow,
              updatedAt: utcNow,
            ),
          );

      await _db
          .into(_db.goalChangeRequests)
          .insert(
            GoalChangeRequestsCompanion.insert(
              id: requestId,
              goalId: updatedGoal.id,
              requestedChangeJson: patch.toJson(),
              reason: justification,
              submittedAt: utcNow,
              status: Value(ChangeRequestStatus.emergencyApplied.dbValue),
              isEmergency: const Value(true),
              emergencyCategory: Value(category.dbValue),
              resultingVersionId: Value(versionId),
              reviewedAt: Value(utcNow),
              reviewNote: Value(
                'Immediate emergency authorization (${category.label})',
              ),
              createdAt: utcNow,
              updatedAt: utcNow,
            ),
          );

      await _db
          .into(_db.auditLogs)
          .insert(
            AuditLogsCompanion.insert(
              id: auditLogId,
              entityType: 'goal',
              entityId: updatedGoal.id,
              action: 'emergency_change_applied',
              payloadJson: Value(
                jsonEncode(<String, Object?>{
                  'requestId': requestId,
                  'versionId': versionId,
                  'versionNumber': updatedGoal.currentVersion,
                  'emergencyCategory': category.dbValue,
                  'patch': patch.toJsonMap(),
                }),
              ),
              reason: Value(justification),
              isEmergency: const Value(true),
              occurredAt: utcNow,
              createdAt: utcNow,
              updatedAt: utcNow,
            ),
          );
    });

    return GoalVersion(
      id: versionId,
      goalId: updatedGoal.id,
      versionNumber: updatedGoal.currentVersion,
      snapshotJson: snapshotJson,
      changeReason: justification,
      changeRequestId: requestId,
      isEmergency: true,
      effectiveAt: utcNow,
    );
  }

  // --- Row Mappers ---

  LifeArea _mapLifeArea(LifeAreaRow row) => LifeArea(
    id: row.id,
    name: row.name,
    description: row.description,
    colorHex: row.colorHex,
    sortOrder: row.sortOrder,
    createdAt: row.createdAt,
    updatedAt: row.updatedAt,
  );

  StrategicGoal _mapGoal(GoalRow row) => StrategicGoal(
    id: row.id,
    lifeAreaId: row.lifeAreaId,
    title: row.title,
    description: row.description,
    rationale: row.rationale,
    targetDate: row.targetDate,
    status: GoalStatus.fromDbValue(row.status),
    currentVersion: row.currentVersion,
    isLocked: row.isLocked,
    createdAt: row.createdAt,
    updatedAt: row.updatedAt,
  );

  GoalMetric _mapMetric(GoalMetricRow row) => GoalMetric(
    id: row.id,
    goalId: row.goalId,
    name: row.name,
    unit: row.unit,
    targetValue: row.targetValue,
    currentValue: row.currentValue,
    createdAt: row.createdAt,
    updatedAt: row.updatedAt,
  );

  GoalVersion _mapVersion(GoalVersionRow row) => GoalVersion(
    id: row.id,
    goalId: row.goalId,
    versionNumber: row.versionNumber,
    snapshotJson: row.snapshotJson,
    changeReason: row.changeReason,
    changeRequestId: row.changeRequestId,
    isEmergency: row.isEmergency,
    effectiveAt: row.effectiveAt,
  );

  GoalChangeRequest _mapChangeRequest(GoalChangeRequestRow row) =>
      GoalChangeRequest(
        id: row.id,
        goalId: row.goalId,
        requestedChangeJson: row.requestedChangeJson,
        reason: row.reason,
        submittedAt: row.submittedAt,
        status: ChangeRequestStatus.fromDbValue(row.status),
        isEmergency: row.isEmergency,
        emergencyCategory: row.emergencyCategory == null
            ? null
            : EmergencyCategory.fromDbValue(row.emergencyCategory!),
        monthlyReviewId: row.monthlyReviewId,
        resultingVersionId: row.resultingVersionId,
        reviewedAt: row.reviewedAt,
        reviewNote: row.reviewNote,
      );

  AuditLogEntry _mapAuditLog(AuditLogRow row) => AuditLogEntry(
    id: row.id,
    entityType: row.entityType,
    entityId: row.entityId,
    action: row.action,
    actorId: row.actorId,
    payloadJson: row.payloadJson,
    reason: row.reason,
    isEmergency: row.isEmergency,
    occurredAt: row.occurredAt,
  );
}
