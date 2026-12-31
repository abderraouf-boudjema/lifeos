import 'package:flutter/foundation.dart';

enum ProjectStatus {
  active('active', 'Active'),
  onHold('on_hold', 'On hold'),
  completed('completed', 'Completed'),
  archived('archived', 'Archived');

  const ProjectStatus(this.dbValue, this.label);

  final String dbValue;
  final String label;

  static ProjectStatus fromDbValue(String value) {
    return ProjectStatus.values.firstWhere(
      (s) => s.dbValue == value,
      orElse: () => ProjectStatus.active,
    );
  }
}

@immutable
class ProjectItem {
  const ProjectItem({
    required this.id,
    required this.name,
    required this.description,
    required this.status,
    required this.createdAt,
    required this.updatedAt,
    this.goalId,
    this.lifeAreaId,
    this.targetDate,
  });

  final String id;
  final String? goalId;
  final String? lifeAreaId;
  final String name;
  final String description;
  final ProjectStatus status;
  final DateTime? targetDate;
  final DateTime createdAt;
  final DateTime updatedAt;
}
