import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/database_provider.dart';
import '../domain/calendar_event_item.dart';
import '../domain/calendar_repository.dart';
import 'drift_calendar_repository.dart';

final calendarRepositoryProvider = Provider<CalendarRepository>((ref) {
  return DriftCalendarRepository(ref.watch(appDatabaseProvider));
});

final calendarEventsStreamProvider = StreamProvider<List<CalendarEventItem>>((
  ref,
) {
  return ref.watch(calendarRepositoryProvider).watchEvents();
});
