import 'package:flutter/foundation.dart';

enum TaskPriority {
  low('low', 'Low'),
  medium('medium', 'Medium'),
  high('high', 'High'),
  urgent('urgent', 'Urgent');

  const TaskPriority(this.dbValue, this.label);

  final String dbValue;
  final String label;

  static TaskPriority fromDbValue(String value) {
    return TaskPriority.values.firstWhere(
      (p) => p.dbValue == value,
      orElse: () => TaskPriority.medium,
    );
  }
}

enum TaskStatus {
  todo('todo', 'To do'),
  inProgress('in_progress', 'In progress'),
  completed('completed', 'Completed'),
  postponed('postponed', 'Postponed'),
  cancelled('cancelled', 'Cancelled');

  const TaskStatus(this.dbValue, this.label);

  final String dbValue;
  final String label;

  bool get isOpen =>
      this == TaskStatus.todo ||
      this == TaskStatus.inProgress ||
      this == TaskStatus.postponed;

  static TaskStatus fromDbValue(String value) {
    return TaskStatus.values.firstWhere(
      (s) => s.dbValue == value,
      orElse: () => TaskStatus.todo,
    );
  }
}

enum RecurrenceRule {
  none('none', 'Does not repeat'),
  daily('daily', 'Daily'),
  weekly('weekly', 'Weekly'),
  monthly('monthly', 'Monthly');

  const RecurrenceRule(this.dbValue, this.label);

  final String dbValue;
  final String label;

  static RecurrenceRule fromDbValue(String? value) {
    if (value == null || value.isEmpty) return RecurrenceRule.none;
    return RecurrenceRule.values.firstWhere(
      (r) => r.dbValue == value,
      orElse: () => RecurrenceRule.none,
    );
  }

  DateTime? nextDueDate(DateTime from) => switch (this) {
    RecurrenceRule.none => null,
    RecurrenceRule.daily => from.add(const Duration(days: 1)),
    RecurrenceRule.weekly => from.add(const Duration(days: 7)),
    RecurrenceRule.monthly => DateTime(
      from.year,
      from.month + 1,
      from.day,
      from.hour,
      from.minute,
    ),
  };
}

@immutable
class TaskItem {
  const TaskItem({
    required this.id,
    required this.title,
    required this.notes,
    required this.priority,
    required this.status,
    required this.postponedCount,
    required this.recurrence,
    required this.createdAt,
    required this.updatedAt,
    this.goalId,
    this.projectId,
    this.dueAt,
    this.completedAt,
  });

  final String id;
  final String? goalId;
  final String? projectId;
  final String title;
  final String notes;
  final TaskPriority priority;
  final TaskStatus status;
  final DateTime? dueAt;
  final DateTime? completedAt;
  final int postponedCount;
  final RecurrenceRule recurrence;
  final DateTime createdAt;
  final DateTime updatedAt;
}
