/// Lifecycle status of a strategic goal.
enum GoalStatus {
  active('active', 'Active'),
  paused('paused', 'Paused'),
  completed('completed', 'Completed'),
  archived('archived', 'Archived');

  const GoalStatus(this.dbValue, this.label);

  final String dbValue;
  final String label;

  static GoalStatus fromDbValue(String value) {
    return GoalStatus.values.firstWhere(
      (s) => s.dbValue == value,
      orElse: () => GoalStatus.active,
    );
  }
}

/// Review status of a formal goal change request or emergency override.
enum ChangeRequestStatus {
  pending('pending', 'Pending review'),
  approved('approved', 'Approved'),
  rejected('rejected', 'Rejected'),
  emergencyApplied('emergency_applied', 'Emergency applied');

  const ChangeRequestStatus(this.dbValue, this.label);

  final String dbValue;
  final String label;

  static ChangeRequestStatus fromDbValue(String value) {
    return ChangeRequestStatus.values.firstWhere(
      (s) => s.dbValue == value,
      orElse: () => ChangeRequestStatus.pending,
    );
  }
}

/// Authorized categories for immediate emergency modifications.
enum EmergencyCategory {
  healthMedical('health_medical', 'Health & medical need'),
  safetyEmergency('safety_emergency', 'Safety & emergency'),
  seriousLifeCircumstance(
    'serious_life_circumstance',
    'Serious unexpected life circumstance',
  );

  const EmergencyCategory(this.dbValue, this.label);

  final String dbValue;
  final String label;

  static EmergencyCategory fromDbValue(String value) {
    return EmergencyCategory.values.firstWhere(
      (c) => c.dbValue == value,
      orElse: () => EmergencyCategory.seriousLifeCircumstance,
    );
  }
}
