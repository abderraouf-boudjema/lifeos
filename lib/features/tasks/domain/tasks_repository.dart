import 'task_item.dart';

/// Flexible operational tasks repository — freely editable at any time.
abstract interface class TasksRepository {
  Stream<List<TaskItem>> watchTasks();
  Future<TaskItem> createTask({
    required String id,
    required String title,
    String notes = '',
    String? goalId,
    String? projectId,
    TaskPriority priority = TaskPriority.medium,
    DateTime? dueAt,
    RecurrenceRule recurrence = RecurrenceRule.none,
    required DateTime now,
  });
  Future<void> updateTask({
    required String id,
    required String title,
    String notes = '',
    String? goalId,
    String? projectId,
    required TaskPriority priority,
    required TaskStatus status,
    DateTime? dueAt,
    bool clearDueAt = false,
    required RecurrenceRule recurrence,
    required DateTime now,
  });
  Future<void> toggleCompleted({
    required TaskItem task,
    required bool completed,
    String? nextRecurringId,
    required DateTime now,
  });
  Future<void> postponeTask({
    required TaskItem task,
    required DateTime newDueAt,
    required DateTime now,
  });
  Future<void> softDeleteTask({required String id, required DateTime now});
}
