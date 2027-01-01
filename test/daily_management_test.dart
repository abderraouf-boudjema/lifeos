import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lifeos/core/database/app_database.dart';
import 'package:lifeos/core/utils/date_key.dart';
import 'package:lifeos/core/utils/id_generator.dart';
import 'package:lifeos/features/calendar/data/drift_calendar_repository.dart';
import 'package:lifeos/features/habits/data/drift_habits_repository.dart';
import 'package:lifeos/features/prayer/data/drift_prayer_repository.dart';
import 'package:lifeos/features/prayer/domain/prayer_models.dart';
import 'package:lifeos/features/tasks/data/drift_tasks_repository.dart';
import 'package:lifeos/features/tasks/domain/task_item.dart';

void main() {
  late AppDatabase db;
  const ids = UuidV4Generator();
  final now = DateTime.utc(2026, 12, 31, 8, 0);

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  test('tasks support postpone counter and recurring completion', () async {
    final repo = DriftTasksRepository(db);
    final task = await repo.createTask(
      id: ids.nextId(),
      title: 'Review German flashcards',
      priority: TaskPriority.high,
      dueAt: DateTime(2026, 12, 31),
      recurrence: RecurrenceRule.daily,
      now: now,
    );

    await repo.postponeTask(
      task: task,
      newDueAt: DateTime(2027, 1, 1),
      now: now,
    );

    var tasks = await repo.watchTasks().first;
    expect(tasks.single.postponedCount, 1);
    expect(tasks.single.status, TaskStatus.postponed);

    // Completing a recurring task creates the next occurrence automatically.
    await repo.toggleCompleted(
      task: tasks.single,
      completed: true,
      nextRecurringId: ids.nextId(),
      now: now,
    );

    tasks = await repo.watchTasks().first;
    expect(tasks, hasLength(2));
    expect(tasks.where((t) => t.status == TaskStatus.completed), hasLength(1));
    expect(tasks.where((t) => t.status == TaskStatus.todo), hasLength(1));
  });

  test('habits toggle completion idempotently per day', () async {
    final repo = DriftHabitsRepository(db);
    final habit = await repo.createHabit(
      id: ids.nextId(),
      name: 'Morning reading',
      now: now,
    );
    final day = DateTime(2026, 12, 31);

    await repo.setHabitCompletion(
      logId: ids.nextId(),
      habitId: habit.id,
      dateLocal: day,
      completed: true,
      now: now,
    );
    await repo.setHabitCompletion(
      logId: ids.nextId(),
      habitId: habit.id,
      dateLocal: day,
      completed: false,
      now: now,
    );

    final logs = await repo
        .watchHabitLogsSince(day.subtract(const Duration(days: 7)))
        .first;
    expect(logs, hasLength(1));
    expect(logs.single.completed, isFalse);
  });

  test('calendar events can be created, updated, and soft-deleted', () async {
    final repo = DriftCalendarRepository(db);
    final event = await repo.createEvent(
      id: ids.nextId(),
      title: 'ISERG research sync',
      startAt: DateTime(2026, 12, 31, 14, 0),
      endAt: DateTime(2026, 12, 31, 15, 0),
      now: now,
    );

    await repo.updateEvent(
      id: event.id,
      title: 'ISERG modelling review',
      startAt: DateTime(2026, 12, 31, 15, 0),
      endAt: DateTime(2026, 12, 31, 16, 0),
      isAllDay: false,
      category: 'research',
      now: now,
    );

    var events = await repo.watchEvents().first;
    expect(events.single.title, 'ISERG modelling review');

    await repo.softDeleteEvent(id: event.id, now: now);
    events = await repo.watchEvents().first;
    expect(events, isEmpty);
  });

  test(
    'prayer records can be logged, corrected, cleared, and aggregated',
    () async {
      final repo = DriftPrayerRepository(db);
      final day1 = formatDateKey(DateTime(2026, 12, 30));
      final day2 = formatDateKey(DateTime(2026, 12, 31));

      await repo.upsertPrayerLog(
        id: ids.nextId(),
        dateKey: day1,
        prayerName: PrayerName.fajr,
        status: PrayerStatus.homeOnTime,
        now: now,
      );
      await repo.upsertPrayerLog(
        id: ids.nextId(),
        dateKey: day2,
        prayerName: PrayerName.fajr,
        status: PrayerStatus.mosqueOnTime,
        now: now,
      );
      await repo.upsertPrayerLog(
        id: ids.nextId(),
        dateKey: day2,
        prayerName: PrayerName.dhuhr,
        status: PrayerStatus.late,
        now: now,
      );
      await repo.upsertPrayerLog(
        id: ids.nextId(),
        dateKey: day2,
        prayerName: PrayerName.asr,
        status: PrayerStatus.notPerformed,
        now: now,
      );

      // Correcting an existing record updates in place without duplicating rows.
      await repo.upsertPrayerLog(
        id: ids.nextId(),
        dateKey: day2,
        prayerName: PrayerName.dhuhr,
        status: PrayerStatus.homeOnTime,
        note: 'Corrected after checking time',
        now: now,
      );

      final day2Logs = await repo.watchLogsForDate(day2).first;
      expect(day2Logs, hasLength(3));
      expect(
        day2Logs.firstWhere((l) => l.prayerName == PrayerName.dhuhr).status,
        PrayerStatus.homeOnTime,
      );

      final rangeLogs = await repo
          .watchLogsInRange(startDateKey: day1, endDateKey: day2)
          .first;
      final stats = PrayerPeriodStats.fromLogs(rangeLogs, daysInPeriod: 2);
      expect(stats.totalExpected, 10);
      expect(stats.totalLogged, 4);
      expect(stats.mosqueOnTime, 1);
      expect(stats.homeOnTime, 2);
      expect(stats.late, 0);
      expect(stats.notPerformed, 1);
      expect(stats.unlogged, 6);

      // Clearing a prayer record soft-deletes it cleanly.
      await repo.clearPrayerLog(
        dateKey: day2,
        prayerName: PrayerName.asr,
        now: now,
      );
      final afterClear = await repo.watchLogsForDate(day2).first;
      expect(afterClear, hasLength(2));

      // Local prayer-time configuration persists cleanly.
      await repo.upsertPrayerSetting(
        id: ids.nextId(),
        prayerName: PrayerName.fajr,
        scheduledTime: '06:12',
        reminderEnabled: true,
        reminderOffsetMinutes: 10,
        now: now,
      );
      final settings = await repo.watchSettings().first;
      expect(settings, hasLength(5));
      final fajr = settings.firstWhere((s) => s.prayerName == PrayerName.fajr);
      expect(fajr.scheduledTime, '06:12');
      expect(fajr.reminderEnabled, isTrue);
      expect(fajr.reminderOffsetMinutes, 10);
    },
  );
}
