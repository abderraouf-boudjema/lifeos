import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/services/core_providers.dart';
import '../../../core/utils/date_key.dart';
import '../../calendar/data/calendar_providers.dart';
import '../../calendar/domain/calendar_event_item.dart';
import '../../habits/data/habits_providers.dart';
import '../../habits/domain/habit_item.dart';
import '../../prayer/data/prayer_providers.dart';
import '../../prayer/domain/prayer_models.dart';
import '../../quran/data/quran_repository.dart';
import '../../quran/domain/quran_models.dart';
import '../../quran/domain/quran_reference.dart';
import '../../tasks/data/tasks_providers.dart';
import '../../tasks/domain/task_item.dart';
import '../domain/assistant_tools.dart';
import 'ollama_client.dart';

/// Translates validated model tool calls into reviewable, locally applied edits.
class AssistantToolExecutor {
  AssistantToolExecutor(this._ref);

  final Ref _ref;

  DateTime get _now => _ref.read(clockProvider).nowUtc().toLocal();

  String _id8(String id) => id.length > 8 ? id.substring(0, 8) : id;
  String _day(DateTime dt) => DateFormat('yyyy-MM-dd').format(dt.toLocal());
  String _clock(DateTime dt) => DateFormat('HH:mm').format(dt.toLocal());

  /// Compact, read-only view of the user's current local data injected into
  /// the system prompt so the model can resolve names, ids, and relative dates.
  String buildContextSnapshot() {
    final now = _now;
    final today = dateOnly(now);
    final horizon = today.add(const Duration(days: 21));
    final events = (_ref.watch(calendarEventsStreamProvider).value ?? const [])
        .where((e) => !e.endAt.isBefore(now))
        .where((e) => !e.startAt.isAfter(horizon))
        .take(40);
    final tasks = (_ref.watch(tasksStreamProvider).value ?? const [])
        .where((t) => t.status.isOpen)
        .take(40);
    final habits = (_ref.watch(habitsStreamProvider).value ?? const [])
        .where((h) => h.isActive)
        .take(25);
    final passages =
        (_ref.watch(quranProgressProvider).value ?? const []).take(40);
    final prayers =
        (_ref.watch(prayerLogsForDateProvider(formatDateKey(today))).value ??
                const [])
            .map((p) => '${p.prayerName.dbValue}:${p.status.dbValue}')
            .join(', ');

    final buffer = StringBuffer()
      ..writeln('Local date/time: ${DateFormat('yyyy-MM-dd HH:mm EEE').format(now)}')
      ..writeln('Today key: ${formatDateKey(today)}')
      ..writeln()
      ..writeln('UPCOMING CALENDAR EVENTS (id | date time | title | category):');
    for (final e in events) {
      buffer.writeln(
        '  ${_id8(e.id)} | ${_day(e.startAt)} ${e.isAllDay ? 'all-day' : '${_clock(e.startAt)}-${_clock(e.endAt)}'}'
        ' | ${e.title} | ${e.category}',
      );
    }
    buffer
      ..writeln()
      ..writeln('OPEN TASKS (id | due | priority | status | title):');
    for (final t in tasks) {
      final due = t.dueAt == null ? 'no due date' : _day(t.dueAt!);
      buffer.writeln(
        '  ${_id8(t.id)} | $due | ${t.priority.dbValue} | ${t.status.dbValue} | ${t.title}',
      );
    }
    buffer
      ..writeln()
      ..writeln('ACTIVE HABITS (id | cadence | name):');
    for (final h in habits) {
      buffer.writeln(
        '  ${_id8(h.id)} | ${h.cadence.dbValue} x${h.targetPerPeriod} | ${h.name}',
      );
    }
    buffer
      ..writeln()
      ..writeln('QURAN PASSAGES (id | surah:ayahs | status | label):');
    for (final p in passages) {
      buffer.writeln(
        '  ${_id8(p.id)} | ${p.surahNumber}:${p.ayahFrom}-${p.ayahTo}'
        ' | ${p.status.dbValue} | ${p.surahName} ${p.ayahFrom}-${p.ayahTo}',
      );
    }
    buffer
      ..writeln()
      ..writeln("TODAY'S PRAYERS: ${prayers.isEmpty ? 'none logged' : prayers}");
    return buffer.toString();
  }

  ({List<AssistantProposal> proposals, List<String> errors}) buildProposals(
    List<OllamaToolCall> calls,
  ) {
    final proposals = <AssistantProposal>[];
    final errors = <String>[];
    for (final call in calls) {
      try {
        final proposal = _build(call);
        if (proposal != null) proposals.add(proposal);
      } catch (e) {
        errors.add('${call.name}: $e');
      }
    }
    return (proposals: proposals, errors: errors);
  }

  AssistantProposal? _build(OllamaToolCall call) {
    final a = call.arguments;
    final now = _now;
    final repo = _ref.read(calendarRepositoryProvider);
    final taskRepo = _ref.read(tasksRepositoryProvider);
    final habitRepo = _ref.read(habitsRepositoryProvider);
    final prayerRepo = _ref.read(prayerRepositoryProvider);
    final quranRepo = _ref.read(quranRepositoryProvider);
    final idGen = _ref.read(idGeneratorProvider);

    switch (call.name) {
      case 'create_calendar_event':
        final title = asString(a['title']);
        final date = parseAssistantDate(a['date'], now: now);
        if (title == null || date == null) {
          throw 'title and valid date are required';
        }
        final startMin = parseAssistantTimeMinutes(a['start_time']) ?? 9 * 60;
        final endMin = parseAssistantTimeMinutes(a['end_time']);
        var start = DateTime(
          date.year,
          date.month,
          date.day,
          startMin ~/ 60,
          startMin % 60,
        );
        var end = endMin == null
            ? start.add(const Duration(hours: 1))
            : DateTime(
                date.year,
                date.month,
                date.day,
                endMin ~/ 60,
                endMin % 60,
              );
        final isAllDay = asBool(a['is_all_day']);
        if (isAllDay) {
          start = date;
          end = DateTime(date.year, date.month, date.day, 23, 59);
        } else if (!end.isAfter(start)) {
          end = start.add(const Duration(hours: 1));
        }
        final category = asString(a['category']) ?? 'work';
        final location = asString(a['location']);
        final description = asString(a['description']) ?? '';
        return AssistantProposal(
          id: idGen.nextId(),
          module: 'Calendar',
          action: 'create',
          title: 'Create time block: $title',
          summary: '${_day(start)} ${isAllDay ? 'all-day' : '${_clock(start)}–${_clock(end)}'} · $category'
              '${location != null ? ' · $location' : ''}',
          apply: () => repo.createEvent(
            id: idGen.nextId(),
            title: title,
            description: description,
            startAt: start,
            endAt: end,
            isAllDay: isAllDay,
            category: category,
            location: location,
            now: now.toUtc(),
          ),
        );

      case 'update_calendar_event':
        final key = asString(a['event_id']);
        final event = _findEvent(key);
        if (event == null) throw 'calendar event "$key" not found';
        final date = parseAssistantDate(a['date'], now: now);
        final startMin = parseAssistantTimeMinutes(a['start_time']);
        final endMin = parseAssistantTimeMinutes(a['end_time']);
        final newTitle = asString(a['title']) ?? event.title;
        final newCategory = asString(a['category']) ?? event.category;
        final newLocation =
            a.containsKey('location') ? asString(a['location']) : event.location;
        final newDesc =
            asString(a['description']) ?? event.description;
        final newAllDay =
            a.containsKey('is_all_day') ? asBool(a['is_all_day'], fallback: event.isAllDay) : event.isAllDay;
        final baseDay = date ?? dateOnly(event.startAt.toLocal());
        var newStart = startMin == null
            ? DateTime(
                baseDay.year,
                baseDay.month,
                baseDay.day,
                event.startAt.toLocal().hour,
                event.startAt.toLocal().minute,
              )
            : DateTime(
                baseDay.year,
                baseDay.month,
                baseDay.day,
                startMin ~/ 60,
                startMin % 60,
              );
        var newEnd = endMin == null
            ? DateTime(
                baseDay.year,
                baseDay.month,
                baseDay.day,
                event.endAt.toLocal().hour,
                event.endAt.toLocal().minute,
              )
            : DateTime(
                baseDay.year,
                baseDay.month,
                baseDay.day,
                endMin ~/ 60,
                endMin % 60,
              );
        if (newAllDay) {
          newStart = baseDay;
          newEnd = DateTime(baseDay.year, baseDay.month, baseDay.day, 23, 59);
        } else if (!newEnd.isAfter(newStart)) {
          newEnd = newStart.add(const Duration(hours: 1));
        }
        return AssistantProposal(
          id: idGen.nextId(),
          module: 'Calendar',
          action: 'update',
          title: 'Update event: ${event.title}',
          summary: '→ $newTitle · ${_day(newStart)} '
              '${newAllDay ? 'all-day' : '${_clock(newStart)}–${_clock(newEnd)}'} · $newCategory',
          apply: () => repo.updateEvent(
            id: event.id,
            title: newTitle,
            description: newDesc,
            goalId: event.goalId,
            taskId: event.taskId,
            startAt: newStart,
            endAt: newEnd,
            isAllDay: newAllDay,
            category: newCategory,
            location: newLocation,
            now: now.toUtc(),
          ),
        );

      case 'delete_calendar_event':
        final key = asString(a['event_id']);
        final event = _findEvent(key);
        if (event == null) throw 'calendar event "$key" not found';
        return AssistantProposal(
          id: idGen.nextId(),
          module: 'Calendar',
          action: 'delete',
          title: 'Delete event: ${event.title}',
          summary: '${_day(event.startAt)} ${_clock(event.startAt)}',
          apply: () => repo.softDeleteEvent(
            id: event.id,
            now: now.toUtc(),
          ),
        );

      case 'create_task':
        final title = asString(a['title']);
        if (title == null) throw 'title is required';
        final due = combineDateAndTime(a['due_date'], a['due_time'], now: now);
        final priority = _priority(a['priority']);
        final notes = asString(a['notes']) ?? '';
        return AssistantProposal(
          id: idGen.nextId(),
          module: 'Tasks',
          action: 'create',
          title: 'Create task: $title',
          summary: '${due == null ? 'no due date' : '${_day(due)} ${_clock(due)}'} · ${priority.label}',
          apply: () => taskRepo.createTask(
            id: idGen.nextId(),
            title: title,
            notes: notes,
            priority: priority,
            dueAt: due,
            now: now.toUtc(),
          ),
        );

      case 'update_task':
        final key = asString(a['task_id']);
        final task = _findTask(key);
        if (task == null) throw 'task "$key" not found';
        final newTitle = asString(a['title']) ?? task.title;
        final newPriority = a.containsKey('priority')
            ? _priority(a['priority'])
            : task.priority;
        final newStatus = a.containsKey('status')
            ? _taskStatus(a['status'])
            : task.status;
        final newNotes = asString(a['notes']) ?? task.notes;
        final clearDue = asBool(a['clear_due_date']);
        final dueDate = parseAssistantDate(a['due_date'], now: now);
        final dueTime = parseAssistantTimeMinutes(a['due_time']);
        DateTime? newDue;
        if (!clearDue) {
          final base = dueDate ?? task.dueAt?.toLocal();
          if (base != null) {
            final minutes = dueTime ??
                (task.dueAt != null
                    ? task.dueAt!.toLocal().hour * 60 +
                        task.dueAt!.toLocal().minute
                    : null);
            newDue = minutes == null
                ? DateTime(base.year, base.month, base.day)
                : DateTime(
                    base.year,
                    base.month,
                    base.day,
                    minutes ~/ 60,
                    minutes % 60,
                  );
          }
        }
        return AssistantProposal(
          id: idGen.nextId(),
          module: 'Tasks',
          action: 'update',
          title: 'Update task: ${task.title}',
          summary: '→ $newTitle · ${newStatus.label} · ${newPriority.label}'
              '${newDue != null ? ' · due ${_day(newDue)}' : clearDue ? ' · due cleared' : ''}',
          apply: () => taskRepo.updateTask(
            id: task.id,
            title: newTitle,
            notes: newNotes,
            goalId: task.goalId,
            projectId: task.projectId,
            priority: newPriority,
            status: newStatus,
            dueAt: newDue,
            clearDueAt: clearDue,
            recurrence: task.recurrence,
            now: now.toUtc(),
          ),
        );

      case 'delete_task':
        final key = asString(a['task_id']);
        final task = _findTask(key);
        if (task == null) throw 'task "$key" not found';
        return AssistantProposal(
          id: idGen.nextId(),
          module: 'Tasks',
          action: 'delete',
          title: 'Delete task: ${task.title}',
          summary: task.dueAt == null ? 'No due date' : 'Due ${_day(task.dueAt!)}',
          apply: () => taskRepo.softDeleteTask(
            id: task.id,
            now: now.toUtc(),
          ),
        );

      case 'create_habit':
        final name = asString(a['name']);
        if (name == null) throw 'name is required';
        final cadence = _cadence(a['cadence']);
        final target = (asInt(a['target_per_period']) ?? 1).clamp(1, 99);
        return AssistantProposal(
          id: idGen.nextId(),
          module: 'Habits',
          action: 'create',
          title: 'Create habit: $name',
          summary: '${cadence.label} · $target per period',
          apply: () => habitRepo.createHabit(
            id: idGen.nextId(),
            name: name,
            description: asString(a['description']) ?? '',
            cadence: cadence,
            targetPerPeriod: target,
            now: now.toUtc(),
          ),
        );

      case 'set_habit_completion':
        final key = asString(a['habit_id']);
        final habit = _findHabit(key);
        if (habit == null) throw 'habit "$key" not found';
        final date = parseAssistantDate(a['date'], now: now);
        if (date == null) throw 'valid date is required';
        final completed = asBool(a['completed']);
        final note = asString(a['note']);
        final logId = idGen.nextId();
        return AssistantProposal(
          id: idGen.nextId(),
          module: 'Habits',
          action: completed ? 'complete' : 'clear',
          title: '${completed ? 'Complete' : 'Unmark'} habit: ${habit.name}',
          summary: _day(date),
          apply: () => habitRepo.setHabitCompletion(
            logId: logId,
            habitId: habit.id,
            dateLocal: date,
            completed: completed,
            note: note,
            now: now.toUtc(),
          ),
        );

      case 'delete_habit':
        final key = asString(a['habit_id']);
        final habit = _findHabit(key);
        if (habit == null) throw 'habit "$key" not found';
        return AssistantProposal(
          id: idGen.nextId(),
          module: 'Habits',
          action: 'delete',
          title: 'Delete habit: ${habit.name}',
          summary: habit.cadence.label,
          apply: () => habitRepo.softDeleteHabit(
            id: habit.id,
            now: now.toUtc(),
          ),
        );

      case 'set_prayer_log':
        final date = parseAssistantDate(a['date'], now: now);
        final prayer = _prayerName(a['prayer_name']);
        final status = _prayerStatus(a['status']);
        if (date == null) throw 'valid date is required';
        final note = asString(a['note']);
        return AssistantProposal(
          id: idGen.nextId(),
          module: 'Prayer',
          action: 'log',
          title: 'Set ${prayer.label}: ${status.label}',
          summary: _day(date),
          apply: () => prayerRepo.upsertPrayerLog(
            id: idGen.nextId(),
            dateKey: formatDateKey(date),
            prayerName: prayer,
            status: status,
            note: note,
            now: now.toUtc(),
          ),
        );

      case 'clear_prayer_log':
        final date = parseAssistantDate(a['date'], now: now);
        final prayer = _prayerName(a['prayer_name']);
        if (date == null) throw 'valid date is required';
        return AssistantProposal(
          id: idGen.nextId(),
          module: 'Prayer',
          action: 'delete',
          title: 'Clear ${prayer.label} log',
          summary: _day(date),
          apply: () => prayerRepo.clearPrayerLog(
            dateKey: formatDateKey(date),
            prayerName: prayer,
            now: now.toUtc(),
          ),
        );

      case 'add_quran_passage':
        final surah = asInt(a['surah_number']);
        final from = asInt(a['ayah_from']);
        final to = asInt(a['ayah_to']);
        if (surah == null || from == null || to == null) {
          throw 'surah_number, ayah_from, and ayah_to are required';
        }
        if (surah < 1 || surah > 114 || from < 1 || to < from) {
          throw 'invalid surah or ayah range';
        }
        final reference = _ref.read(quranReferenceProvider).value;
        final meta = reference?.surahByNumber(surah);
        final totalAyahs = meta?.verseCount ?? to;
        if (to > totalAyahs) throw 'ayah_to exceeds surah verse count ($totalAyahs)';
        final status = _memorizationStatus(a['status']);
        final notes = asString(a['notes']) ?? '';
        final interval = (asInt(a['interval_days']) ?? 1).clamp(1, 365);
        return AssistantProposal(
          id: idGen.nextId(),
          module: 'Quran',
          action: 'create',
          title: 'Add passage: ${meta?.transliteration ?? 'Surah $surah'} $from-$to',
          summary: '${status.label} · $totalAyahs ayahs in surah',
          apply: () => quranRepo.addProgress(
            id: idGen.nextId(),
            surahNumber: surah,
            surahName: meta?.transliteration ?? 'Surah $surah',
            ayahFrom: from,
            ayahTo: to,
            totalAyahs: totalAyahs,
            status: status,
            notes: notes,
            intervalDays: interval,
            now: now.toUtc(),
          ),
        );

      case 'update_quran_passage':
        final key = asString(a['passage_id']);
        final passage = _findPassage(key);
        if (passage == null) throw 'Quran passage "$key" not found';
        final status = a.containsKey('status')
            ? _memorizationStatus(a['status'])
            : passage.status;
        final notes = asString(a['notes']) ?? passage.notes;
        return AssistantProposal(
          id: idGen.nextId(),
          module: 'Quran',
          action: 'update',
          title: 'Update passage: ${passage.surahName} ${passage.ayahFrom}-${passage.ayahTo}',
          summary: '→ ${status.label}',
          apply: () => quranRepo.updateProgressStatus(
            id: passage.id,
            status: status,
            now: now.toUtc(),
          ),
        );

      case 'delete_quran_passage':
        final key = asString(a['passage_id']);
        final passage = _findPassage(key);
        if (passage == null) throw 'Quran passage "$key" not found';
        return AssistantProposal(
          id: idGen.nextId(),
          module: 'Quran',
          action: 'delete',
          title: 'Delete passage: ${passage.surahName} ${passage.ayahFrom}-${passage.ayahTo}',
          summary: passage.status.label,
          apply: () => quranRepo.softDeletePassage(
            id: passage.id,
            now: now.toUtc(),
          ),
        );

      case 'log_quran_session':
        final type = _sessionType(a['session_type']);
        final surah = asInt(a['surah_number']);
        final from = asInt(a['ayah_from']);
        final to = asInt(a['ayah_to']);
        final durationMinutes = asInt(a['duration_minutes']) ?? 15;
        final start = now.subtract(Duration(minutes: durationMinutes.clamp(1, 600)));
        return AssistantProposal(
          id: idGen.nextId(),
          module: 'Quran',
          action: 'log',
          title: 'Log ${type.label} session',
          summary: '${durationMinutes} min'
              '${surah != null ? ' · Surah $surah${from != null ? ':$from${to != null ? '-$to' : ''}' : ''}' : ''}',
          apply: () => quranRepo.logSession(
            id: idGen.nextId(),
            sessionType: type,
            surahNumber: surah,
            ayahFrom: from,
            ayahTo: to,
            startedAt: start,
            endedAt: now.toUtc(),
            durationSeconds: durationMinutes.clamp(1, 600) * 60,
            notes: asString(a['notes']) ?? '',
            now: now.toUtc(),
          ),
        );

      default:
        throw 'unknown tool "${call.name}"';
    }
  }

  CalendarEventItem? _findEvent(String? key) {
    if (key == null) return null;
    final k = key.toLowerCase();
    final events = _ref.read(calendarEventsStreamProvider).value ?? const [];
    for (final e in events) {
      if (e.id.toLowerCase() == k || e.id.toLowerCase().startsWith(k)) return e;
    }
    for (final e in events) {
      if (e.title.toLowerCase() == k) return e;
    }
    for (final e in events) {
      if (e.title.toLowerCase().contains(k)) return e;
    }
    return null;
  }

  TaskItem? _findTask(String? key) {
    if (key == null) return null;
    final k = key.toLowerCase();
    final tasks = _ref.read(tasksStreamProvider).value ?? const [];
    for (final t in tasks) {
      if (t.id.toLowerCase() == k || t.id.toLowerCase().startsWith(k)) return t;
    }
    for (final t in tasks) {
      if (t.title.toLowerCase() == k) return t;
    }
    for (final t in tasks) {
      if (t.title.toLowerCase().contains(k)) return t;
    }
    return null;
  }

  HabitItem? _findHabit(String? key) {
    if (key == null) return null;
    final k = key.toLowerCase();
    final habits = _ref.read(habitsStreamProvider).value ?? const [];
    for (final h in habits) {
      if (h.id.toLowerCase() == k || h.id.toLowerCase().startsWith(k)) return h;
    }
    for (final h in habits) {
      if (h.name.toLowerCase() == k) return h;
    }
    for (final h in habits) {
      if (h.name.toLowerCase().contains(k)) return h;
    }
    return null;
  }

  QuranProgressItem? _findPassage(String? key) {
    if (key == null) return null;
    final k = key.toLowerCase();
    final passages = _ref.read(quranProgressProvider).value ?? const [];
    for (final p in passages) {
      if (p.id.toLowerCase() == k || p.id.toLowerCase().startsWith(k)) return p;
    }
    for (final p in passages) {
      final label = '${p.surahName} ${p.ayahFrom}-${p.ayahTo}'.toLowerCase();
      if (label == k || label.contains(k) || p.surahName.toLowerCase() == k) {
        return p;
      }
    }
    return null;
  }

  TaskPriority _priority(Object? raw) => switch (asString(raw)?.toLowerCase()) {
      'low' => TaskPriority.low,
      'high' => TaskPriority.high,
      'urgent' => TaskPriority.urgent,
      _ => TaskPriority.medium,
    };

  TaskStatus _taskStatus(Object? raw) =>
      TaskStatus.fromDbValue(asString(raw)?.toLowerCase() ?? 'todo');

  HabitCadence _cadence(Object? raw) =>
      HabitCadence.fromDbValue(asString(raw)?.toLowerCase() ?? 'daily');

  PrayerName _prayerName(Object? raw) =>
      PrayerName.fromDbValue(asString(raw)?.toLowerCase() ?? 'fajr');

  PrayerStatus _prayerStatus(Object? raw) =>
      PrayerStatus.fromDbValue(asString(raw)?.toLowerCase() ?? 'not_performed');

  MemorizationStatus _memorizationStatus(Object? raw) =>
      MemorizationStatus.fromDbValue(asString(raw)?.toLowerCase() ?? 'in_progress');

  QuranSessionType _sessionType(Object? raw) =>
      QuranSessionType.fromDbValue(asString(raw)?.toLowerCase() ?? 'memorization');
}
