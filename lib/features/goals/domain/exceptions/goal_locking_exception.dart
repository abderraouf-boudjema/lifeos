/// Base domain exception for Goal Locking Engine violations.
sealed class GoalLockingException implements Exception {
  const GoalLockingException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Thrown when code attempts to modify a locked strategic goal directly.
class GoalLockedException extends GoalLockingException {
  const GoalLockedException([
    super.message =
        'Strategic goals are locked. Submit a formal change request for '
        'monthly review, or use the documented emergency path for health, '
        'safety, or serious unexpected circumstances.',
  ]);
}

class GoalNotFoundException extends GoalLockingException {
  const GoalNotFoundException(String goalId)
    : super('Strategic goal not found: $goalId');
}

class ChangeRequestNotFoundException extends GoalLockingException {
  const ChangeRequestNotFoundException(String requestId)
    : super('Change request not found: $requestId');
}

class InvalidChangeRequestException extends GoalLockingException {
  const InvalidChangeRequestException(super.message);
}

class MonthlyReviewRequiredException extends GoalLockingException {
  const MonthlyReviewRequiredException([
    super.message =
        'Non-emergency goal changes must be reviewed during a monthly review. '
        'If this is a health, safety, or serious unexpected circumstance, use '
        'the emergency exception path.',
  ]);
}

class EmergencyJustificationRequiredException extends GoalLockingException {
  const EmergencyJustificationRequiredException([
    super.message =
        'Emergency changes require a documented justification explaining the '
        'circumstance.',
  ]);
}
