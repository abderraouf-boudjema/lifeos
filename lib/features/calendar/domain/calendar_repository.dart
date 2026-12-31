import 'calendar_event_item.dart';

abstract interface class CalendarRepository {
  Stream<List<CalendarEventItem>> watchEvents();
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
  });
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
  });
  Future<void> softDeleteEvent({required String id, required DateTime now});
}
