import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart';
import '../domain/calendar_event_item.dart';
import '../domain/calendar_repository.dart';

class DriftCalendarRepository implements CalendarRepository {
  DriftCalendarRepository(this._db);

  final AppDatabase _db;

  @override
  Stream<List<CalendarEventItem>> watchEvents() {
    final query = _db.select(_db.calendarEvents)
      ..where((t) => t.deletedAt.isNull())
      ..orderBy([(t) => OrderingTerm.asc(t.startAt)]);
    return query.watch().map((rows) => rows.map(_mapEvent).toList());
  }

  @override
  Future<CalendarEventItem> createEvent({
    required String id,
    required String title,
    String description = '',
    String? goalId,
    String? taskId,
    required DateTime startAt,
    required DateTime endAt,
    bool isAllDay = false,
    String category = 'general',
    String? location,
    required DateTime now,
  }) async {
    final utcNow = now.toUtc();
    final utcStart = startAt.toUtc();
    final utcEnd = endAt.toUtc();
    final trimmedTitle = title.trim();
    final trimmedDesc = description.trim();
    final trimmedLocation = location?.trim();

    await _db
        .into(_db.calendarEvents)
        .insert(
          CalendarEventsCompanion.insert(
            id: id,
            goalId: Value(goalId),
            taskId: Value(taskId),
            title: trimmedTitle,
            description: Value(trimmedDesc),
            startAt: utcStart,
            endAt: utcEnd,
            isAllDay: Value(isAllDay),
            category: Value(category),
            location: Value(
              trimmedLocation == null || trimmedLocation.isEmpty
                  ? null
                  : trimmedLocation,
            ),
            createdAt: utcNow,
            updatedAt: utcNow,
          ),
        );

    return CalendarEventItem(
      id: id,
      goalId: goalId,
      taskId: taskId,
      title: trimmedTitle,
      description: trimmedDesc,
      startAt: utcStart,
      endAt: utcEnd,
      isAllDay: isAllDay,
      category: category,
      location: trimmedLocation == null || trimmedLocation.isEmpty
          ? null
          : trimmedLocation,
      createdAt: utcNow,
      updatedAt: utcNow,
    );
  }

  @override
  Future<void> updateEvent({
    required String id,
    required String title,
    String description = '',
    String? goalId,
    String? taskId,
    required DateTime startAt,
    required DateTime endAt,
    required bool isAllDay,
    required String category,
    String? location,
    required DateTime now,
  }) async {
    final trimmedLocation = location?.trim();
    await (_db.update(_db.calendarEvents)..where((t) => t.id.equals(id))).write(
      CalendarEventsCompanion(
        title: Value(title.trim()),
        description: Value(description.trim()),
        goalId: Value(goalId),
        taskId: Value(taskId),
        startAt: Value(startAt.toUtc()),
        endAt: Value(endAt.toUtc()),
        isAllDay: Value(isAllDay),
        category: Value(category),
        location: Value(
          trimmedLocation == null || trimmedLocation.isEmpty
              ? null
              : trimmedLocation,
        ),
        updatedAt: Value(now.toUtc()),
      ),
    );
  }

  @override
  Future<void> softDeleteEvent({
    required String id,
    required DateTime now,
  }) async {
    final utcNow = now.toUtc();
    await (_db.update(_db.calendarEvents)..where((t) => t.id.equals(id))).write(
      CalendarEventsCompanion(
        deletedAt: Value(utcNow),
        updatedAt: Value(utcNow),
      ),
    );
  }

  CalendarEventItem _mapEvent(CalendarEventRow row) => CalendarEventItem(
    id: row.id,
    goalId: row.goalId,
    taskId: row.taskId,
    title: row.title,
    description: row.description,
    startAt: row.startAt,
    endAt: row.endAt,
    isAllDay: row.isAllDay,
    category: row.category,
    location: row.location,
    createdAt: row.createdAt,
    updatedAt: row.updatedAt,
  );
}
