import '../../../../core/utils/clock.dart';
import '../../../../core/utils/id_generator.dart';
import '../entities/goal_enums.dart';
import '../entities/strategic_goal.dart';
import '../exceptions/goal_locking_exception.dart';
import '../repositories/goals_repository.dart';

/// Core domain service enforcing LifeOS's Goal Locking policies.
///
/// Rules enforced here (and reinforced by SQLite triggers in schema v2):
/// 1. Strategic goals cannot be directly edited.
/// 2. Standard changes require a formal [GoalChangeRequest] with a valid patch
///    and explicit reason.
/// 3. Non-emergency requests are approved only during a monthly review.
/// 4. Approved changes atomically create a new immutable [GoalVersion] and
///    record audit logs.
/// 5. Rejected requests remain permanently in history and audit logs.
/// 6. Emergency changes (health, safety, serious unexpected life
///    circumstances) use a separate immediate path that must be documented.
class GoalLockingEngine {
  const GoalLockingEngine({
    required this._repository,
    required IdGenerator idGenerator,
    required this._clock,
  }) : _ids = idGenerator;

  static const int minReasonLength = 10;

  final GoalsRepository _repository;
  final IdGenerator _ids;
  final Clock _clock;

  /// Explicitly rejects any direct edit attempt on a strategic goal.
  Never rejectDirectModification() {
    throw const GoalLockedException();
  }

  /// Creates a new locked strategic goal along with its `v1` snapshot and
  /// `goal_created` audit log entry.
  Future<StrategicGoal> createGoal({
    required String title,
    String description = '',
    String rationale = '',
    String? lifeAreaId,
    DateTime? targetDate,
  }) async {
    final trimmedTitle = title.trim();
    if (trimmedTitle.isEmpty) {
      throw const InvalidChangeRequestException('Goal title cannot be empty.');
    }
    return _repository.createStrategicGoal(
      id: _ids.nextId(),
      initialVersionId: _ids.nextId(),
      auditLogId: _ids.nextId(),
      title: trimmedTitle,
      description: description.trim(),
      rationale: rationale.trim(),
      lifeAreaId: lifeAreaId,
      targetDate: targetDate?.toUtc(),
      now: _clock.nowUtc(),
    );
  }

  /// Submits a formal change request for a locked strategic goal.
  ///
  /// The goal itself is NOT modified until the request is approved during a
  /// monthly review.
  Future<GoalChangeRequest> submitChangeRequest({
    required String goalId,
    required GoalChangePatch patch,
    required String reason,
  }) async {
    final goal = await _repository.getGoalById(goalId);
    if (goal == null) throw GoalNotFoundException(goalId);

    final trimmedReason = reason.trim();
    if (trimmedReason.length < minReasonLength) {
      throw const InvalidChangeRequestException(
        'Please explain why this goal should change (at least 10 characters).',
      );
    }

    if (patch.isEmpty || !patch.hasEffectiveChange(goal)) {
      throw const InvalidChangeRequestException(
        'The change request must modify at least one goal field.',
      );
    }

    if (patch.title != null && patch.title!.trim().isEmpty) {
      throw const InvalidChangeRequestException('Goal title cannot be empty.');
    }

    return _repository.insertPendingChangeRequest(
      id: _ids.nextId(),
      goalId: goalId,
      patch: patch,
      reason: trimmedReason,
      auditLogId: _ids.nextId(),
      now: _clock.nowUtc(),
    );
  }

  /// Decides a pending change request.
  ///
  /// - Rejections can be recorded at any time and remain in audit history.
  /// - Approvals require [isMonthlyReviewSession] to be true (enforcing the
  ///   monthly review cadence for non-emergency goal changes).
  Future<GoalVersion?> reviewChangeRequest({
    required String requestId,
    required bool approve,
    required String reviewNote,
    required bool isMonthlyReviewSession,
    String? monthlyReviewId,
  }) async {
    final request = await _repository.getChangeRequestById(requestId);
    if (request == null) throw ChangeRequestNotFoundException(requestId);

    if (request.status != ChangeRequestStatus.pending) {
      throw InvalidChangeRequestException(
        'Only pending requests can be reviewed (current: ${request.status.label}).',
      );
    }

    final now = _clock.nowUtc();
    final trimmedNote = reviewNote.trim();

    if (!approve) {
      await _repository.rejectChangeRequest(
        requestId: request.id,
        goalId: request.goalId,
        reviewNote: trimmedNote.isEmpty
            ? 'Rejected during review.'
            : trimmedNote,
        auditLogId: _ids.nextId(),
        monthlyReviewId: monthlyReviewId,
        now: now,
      );
      return null;
    }

    if (!isMonthlyReviewSession) {
      throw const MonthlyReviewRequiredException();
    }

    final goal = await _repository.getGoalById(request.goalId);
    if (goal == null) throw GoalNotFoundException(request.goalId);

    final patch = request.patch;
    if (!patch.hasEffectiveChange(goal)) {
      throw const InvalidChangeRequestException(
        'Requested changes no longer differ from the current goal.',
      );
    }

    final updatedGoal = patch.applyTo(
      goal,
      nextVersion: goal.currentVersion + 1,
      updatedAt: now,
    );

    return _repository.approveChangeRequestAtomically(
      requestId: request.id,
      updatedGoal: updatedGoal,
      versionId: _ids.nextId(),
      changeReason: request.reason,
      reviewNote: trimmedNote.isEmpty
          ? 'Approved during monthly review.'
          : trimmedNote,
      approvalAuditLogId: _ids.nextId(),
      versionAuditLogId: _ids.nextId(),
      monthlyReviewId: monthlyReviewId,
      now: now,
    );
  }

  /// Immediate documented exception path for health, safety, or serious
  /// unexpected life circumstances.
  ///
  /// Bypasses monthly review so LifeOS never becomes a barrier to protecting
  /// the user's health or safety, while keeping a permanent version and audit
  /// record.
  Future<GoalVersion> applyEmergencyChange({
    required String goalId,
    required EmergencyCategory category,
    required GoalChangePatch patch,
    required String justification,
  }) async {
    final trimmedJustification = justification.trim();
    if (trimmedJustification.length < minReasonLength) {
      throw const EmergencyJustificationRequiredException(
        'Emergency changes require a documented justification '
        '(at least 10 characters).',
      );
    }

    final goal = await _repository.getGoalById(goalId);
    if (goal == null) throw GoalNotFoundException(goalId);

    if (patch.isEmpty || !patch.hasEffectiveChange(goal)) {
      throw const InvalidChangeRequestException(
        'Emergency change must modify at least one goal field.',
      );
    }

    if (patch.title != null && patch.title!.trim().isEmpty) {
      throw const InvalidChangeRequestException('Goal title cannot be empty.');
    }

    final now = _clock.nowUtc();
    final updatedGoal = patch.applyTo(
      goal,
      nextVersion: goal.currentVersion + 1,
      updatedAt: now,
    );

    return _repository.applyEmergencyChangeAtomically(
      requestId: _ids.nextId(),
      updatedGoal: updatedGoal,
      patch: patch,
      category: category,
      justification: trimmedJustification,
      versionId: _ids.nextId(),
      auditLogId: _ids.nextId(),
      now: now,
    );
  }
}
