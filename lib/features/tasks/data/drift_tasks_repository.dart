import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart';
import '../domain/task_item.dart';
import '../domain/tasks_repository.dart';

class DriftTasksRepository implements TasksRepository {
  DriftTasksRepository(this._db);

  final AppDatabase _db;

  @override
  Stream<List<TaskItem>> watchTasks() {
    final query = _db.select(_db.tasks)
      ..where((t) => t.deletedAt.isNull())
      ..orderBy([
        (t) => OrderingTerm.asc(t.dueAt),
        (t) => OrderingTerm.desc(t.createdAt),
      ]);
    return query.watch().map((rows) => rows.map(_mapTask).toList());
  }

  @override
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
  }) async {
    final utcNow = now.toUtc();
    final utcDue = dueAt?.toUtc();
    final trimmedTitle = title.trim();
    final trimmedNotes = notes.trim();

    await _db
        .into(_db.tasks)
        .insert(
          TasksCompanion.insert(
            id: id,
            goalId: Value(goalId),
            projectId: Value(projectId),
            title: trimmedTitle,
            notes: Value(trimmedNotes),
            priority: Value(priority.dbValue),
            status: Value(TaskStatus.todo.dbValue),
            dueAt: Value(utcDue),
            recurrenceRule: Value(
              recurrence == RecurrenceRule.none ? null : recurrence.dbValue,
            ),
            createdAt: utcNow,
            updatedAt: utcNow,
          ),
        );

    return TaskItem(
      id: id,
      goalId: goalId,
      projectId: projectId,
      title: trimmedTitle,
      notes: trimmedNotes,
      priority: priority,
      status: TaskStatus.todo,
      dueAt: utcDue,
      postponedCount: 0,
      recurrence: recurrence,
      createdAt: utcNow,
      updatedAt: utcNow,
    );
  }

  @override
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
  }) async {
    final utcNow = now.toUtc();
    await (_db.update(_db.tasks)..where((t) => t.id.equals(id))).write(
      TasksCompanion(
        title: Value(title.trim()),
        notes: Value(notes.trim()),
        goalId: Value(goalId),
        projectId: Value(projectId),
        priority: Value(priority.dbValue),
        status: Value(status.dbValue),
        dueAt: clearDueAt
            ? const Value(null)
            : (dueAt != null ? Value(dueAt.toUtc()) : const Value.absent()),
        completedAt: status == TaskStatus.completed
            ? Value(utcNow)
            : const Value(null),
        recurrenceRule: Value(
          recurrence == RecurrenceRule.none ? null : recurrence.dbValue,
        ),
        updatedAt: Value(utcNow),
      ),
    );
  }

  @override
  Future<void> toggleCompleted({
    required TaskItem task,
    required bool completed,
    String? nextRecurringId,
    required DateTime now,
  }) async {
    final utcNow = now.toUtc();
    await _db.transaction(() async {
      await (_db.update(_db.tasks)..where((t) => t.id.equals(task.id))).write(
        TasksCompanion(
          status: Value(
            completed ? TaskStatus.completed.dbValue : TaskStatus.todo.dbValue,
          ),
          completedAt: Value(completed ? utcNow : null),
          updatedAt: Value(utcNow),
        ),
      );

      if (completed &&
          task.recurrence != RecurrenceRule.none &&
          nextRecurringId != null) {
        final baseDate = task.dueAt?.toLocal() ?? utcNow.toLocal();
        final nextDue = task.recurrence.nextDueDate(baseDate)?.toUtc();
        await _db
            .into(_db.tasks)
            .insert(
              TasksCompanion.insert(
                id: nextRecurringId,
                goalId: Value(task.goalId),
                projectId: Value(task.projectId),
                title: task.title,
                notes: Value(task.notes),
                priority: Value(task.priority.dbValue),
                status: Value(TaskStatus.todo.dbValue),
                dueAt: Value(nextDue),
                recurrenceRule: Value(task.recurrence.dbValue),
                createdAt: utcNow,
                updatedAt: utcNow,
              ),
            );
      }
    });
  }

  @override
  Future<void> postponeTask({
    required TaskItem task,
    required DateTime newDueAt,
    required DateTime now,
  }) async {
    final utcNow = now.toUtc();
    await (_db.update(_db.tasks)..where((t) => t.id.equals(task.id))).write(
      TasksCompanion(
        status: Value(TaskStatus.postponed.dbValue),
        dueAt: Value(newDueAt.toUtc()),
        postponedCount: Value(task.postponedCount + 1),
        updatedAt: Value(utcNow),
      ),
    );
  }

  @override
  Future<void> softDeleteTask({
    required String id,
    required DateTime now,
  }) async {
    final utcNow = now.toUtc();
    await (_db.update(_db.tasks)..where((t) => t.id.equals(id))).write(
      TasksCompanion(deletedAt: Value(utcNow), updatedAt: Value(utcNow)),
    );
  }

  TaskItem _mapTask(TaskRow row) => TaskItem(
    id: row.id,
    goalId: row.goalId,
    projectId: row.projectId,
    title: row.title,
    notes: row.notes,
    priority: TaskPriority.fromDbValue(row.priority),
    status: TaskStatus.fromDbValue(row.status),
    dueAt: row.dueAt,
    completedAt: row.completedAt,
    postponedCount: row.postponedCount,
    recurrence: RecurrenceRule.fromDbValue(row.recurrenceRule),
    createdAt: row.createdAt,
    updatedAt: row.updatedAt,
  );
}
