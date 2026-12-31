import '../entities/goal_enums.dart';
import '../entities/life_area.dart';
import '../entities/strategic_goal.dart';

/// Persistence contract for life areas, strategic goals, version history,
/// change requests, and audit logs.
///
/// Notice there is intentionally NO `updateGoal` or `deleteGoal` method:
/// mutations to strategic goals are only permitted through transactional
/// versioned methods invoked by [GoalLockingEngine].
abstract interface class GoalsRepository {
  // --- Life Areas ---
  Stream<List<LifeArea>> watchLifeAreas();
  Future<LifeArea> createLifeArea({
    required String id,
    required String name,
    String description = '',
    String? colorHex,
    int sortOrder = 0,
    required DateTime now,
  });
  Future<void> updateLifeArea({
    required String id,
    required String name,
    String description = '',
    String? colorHex,
    int sortOrder = 0,
    required DateTime now,
  });
  Future<void> softDeleteLifeArea({required String id, required DateTime now});

  // --- Strategic Goals (Read + Create) ---
  Stream<List<StrategicGoal>> watchGoals({
    String? lifeAreaId,
    GoalStatus? status,
  });
  Stream<StrategicGoal?> watchGoalById(String goalId);
  Future<StrategicGoal?> getGoalById(String goalId);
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
  });

  // --- Measurable Outcomes (Operational Progress) ---
  Stream<List<GoalMetric>> watchGoalMetrics(String goalId);
  Future<GoalMetric> addGoalMetric({
    required String id,
    required String goalId,
    required String name,
    String unit = '',
    required double targetValue,
    double currentValue = 0,
    required DateTime now,
  });
  Future<void> recordMetricProgress({
    required String metricId,
    required double currentValue,
    required DateTime now,
  });

  // --- Version History & Audit Logs ---
  Stream<List<GoalVersion>> watchGoalVersions(String goalId);
  Stream<List<AuditLogEntry>> watchAuditLogs({int limit = 100});

  // --- Change Requests & Locked Mutation Transactions ---
  Stream<List<GoalChangeRequest>> watchChangeRequests({
    String? goalId,
    ChangeRequestStatus? status,
  });
  Future<GoalChangeRequest?> getChangeRequestById(String requestId);

  Future<GoalChangeRequest> insertPendingChangeRequest({
    required String id,
    required String goalId,
    required GoalChangePatch patch,
    required String reason,
    required String auditLogId,
    required DateTime now,
  });

  Future<void> rejectChangeRequest({
    required String requestId,
    required String goalId,
    required String reviewNote,
    required String auditLogId,
    String? monthlyReviewId,
    required DateTime now,
  });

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
  });

  Future<GoalVersion> applyEmergencyChangeAtomically({
    required String requestId,
    required StrategicGoal updatedGoal,
    required GoalChangePatch patch,
    required EmergencyCategory category,
    required String justification,
    required String versionId,
    required String auditLogId,
    required DateTime now,
  });
}
