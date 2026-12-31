import 'package:flutter/foundation.dart';

enum ResourceType {
  book('book', 'Book'),
  paper('paper', 'Paper'),
  course('course', 'Course'),
  video('video', 'Video'),
  notes('notes', 'Notes'),
  link('link', 'Link');

  const ResourceType(this.dbValue, this.label);

  final String dbValue;
  final String label;

  static ResourceType fromDbValue(String value) => ResourceType.values
      .firstWhere((e) => e.dbValue == value, orElse: () => ResourceType.book);
}

enum ProgressStatus {
  planned('planned', 'Planned'),
  inProgress('in_progress', 'In progress'),
  completed('completed', 'Completed');

  const ProgressStatus(this.dbValue, this.label);

  final String dbValue;
  final String label;

  static ProgressStatus fromDbValue(String value) =>
      ProgressStatus.values.firstWhere(
        (e) => e.dbValue == value,
        orElse: () => ProgressStatus.planned,
      );
}

@immutable
class AcademicSubject {
  const AcademicSubject({
    required this.id,
    required this.name,
    required this.description,
    required this.targetHours,
    this.goalId,
    this.code,
  });

  final String id;
  final String? goalId;
  final String name;
  final String? code;
  final String description;
  final double targetHours;
}

@immutable
class StudySessionItem {
  const StudySessionItem({
    required this.id,
    required this.subject,
    required this.topic,
    required this.startedAt,
    required this.durationMinutes,
    required this.notes,
    this.goalId,
    this.projectId,
    this.endedAt,
  });

  final String id;
  final String? goalId;
  final String? projectId;
  final String subject;
  final String topic;
  final DateTime startedAt;
  final DateTime? endedAt;
  final int durationMinutes;
  final String notes;
}

@immutable
class AcademicResource {
  const AcademicResource({
    required this.id,
    required this.title,
    required this.resourceType,
    required this.reference,
    required this.status,
    this.subjectId,
  });

  final String id;
  final String? subjectId;
  final String title;
  final ResourceType resourceType;
  final String reference;
  final ProgressStatus status;
}

@immutable
class StudyPlan {
  const StudyPlan({
    required this.id,
    required this.title,
    required this.description,
    required this.startDate,
    required this.weeklyTargetMinutes,
    required this.status,
    this.subjectId,
    this.endDate,
  });

  final String id;
  final String? subjectId;
  final String title;
  final String description;
  final String startDate;
  final String? endDate;
  final int weeklyTargetMinutes;
  final String status;
}
