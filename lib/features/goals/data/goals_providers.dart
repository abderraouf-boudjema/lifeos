import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/database_provider.dart';
import '../../../core/services/core_providers.dart';
import '../domain/entities/goal_enums.dart';
import '../domain/entities/life_area.dart';
import '../domain/entities/strategic_goal.dart';
import '../domain/repositories/goals_repository.dart';
import '../domain/services/goal_locking_engine.dart';
import 'drift_goals_repository.dart';

final goalsRepositoryProvider = Provider<GoalsRepository>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return DriftGoalsRepository(db);
});

final goalLockingEngineProvider = Provider<GoalLockingEngine>((ref) {
  return GoalLockingEngine(
    repository: ref.watch(goalsRepositoryProvider),
    idGenerator: ref.watch(idGeneratorProvider),
    clock: ref.watch(clockProvider),
  );
});

final lifeAreasStreamProvider = StreamProvider<List<LifeArea>>((ref) {
  return ref.watch(goalsRepositoryProvider).watchLifeAreas();
});

final goalsStreamProvider = StreamProvider<List<StrategicGoal>>((ref) {
  return ref.watch(goalsRepositoryProvider).watchGoals();
});

final goalByIdStreamProvider = StreamProvider.family<StrategicGoal?, String>((
  ref,
  goalId,
) {
  return ref.watch(goalsRepositoryProvider).watchGoalById(goalId);
});

final goalMetricsStreamProvider =
    StreamProvider.family<List<GoalMetric>, String>((ref, goalId) {
      return ref.watch(goalsRepositoryProvider).watchGoalMetrics(goalId);
    });

final goalVersionsStreamProvider =
    StreamProvider.family<List<GoalVersion>, String>((ref, goalId) {
      return ref.watch(goalsRepositoryProvider).watchGoalVersions(goalId);
    });

final allChangeRequestsStreamProvider = StreamProvider<List<GoalChangeRequest>>(
  (ref) {
    return ref.watch(goalsRepositoryProvider).watchChangeRequests();
  },
);

final goalChangeRequestsStreamProvider =
    StreamProvider.family<List<GoalChangeRequest>, String>((ref, goalId) {
      return ref
          .watch(goalsRepositoryProvider)
          .watchChangeRequests(goalId: goalId);
    });

final pendingChangeRequestsCountProvider = Provider<int>((ref) {
  final requests = ref.watch(allChangeRequestsStreamProvider).value;
  if (requests == null) return 0;
  return requests.where((r) => r.status == ChangeRequestStatus.pending).length;
});

final auditLogsStreamProvider = StreamProvider<List<AuditLogEntry>>((ref) {
  return ref.watch(goalsRepositoryProvider).watchAuditLogs();
});
