import 'package:flutter/foundation.dart';

/// A single reviewable edit proposed by the local assistant.
@immutable
class AssistantProposal {
  const AssistantProposal({
    required this.id,
    required this.module,
    required this.action,
    required this.title,
    required this.summary,
    required this.apply,
  });

  final String id;
  final String module;
  final String action;
  final String title;
  final String summary;
  final Future<void> Function() apply;
}

Map<String, dynamic> _prop(
  String description, {
  String type = 'string',
  List<String>? enumValues,
}) {
  return <String, dynamic>{
    'type': type,
    'description': description,
    if (enumValues != null) 'enum': enumValues,
  };
}

Map<String, dynamic> _tool(
  String name,
  String description,
  Map<String, dynamic> properties, {
  List<String> required = const [],
}) {
  return <String, dynamic>{
    'type': 'function',
    'function': <String, dynamic>{
      'name': name,
      'description': description,
      'parameters': <String, dynamic>{
        'type': 'object',
        'properties': properties,
        'required': required,
      },
    },
  };
}

const List<String> _eventCategories = [
  'work',
  'study',
  'personal',
  'health',
  'quran',
  'general',
];
const List<String> _priorities = ['low', 'medium', 'high', 'urgent'];
const List<String> _taskStatuses = [
  'todo',
  'in_progress',
  'completed',
  'postponed',
  'cancelled',
];
const List<String> _habitCadences = ['daily', 'weekly'];
const List<String> _prayerNames = [
  'fajr',
  'dhuhr',
  'asr',
  'maghrib',
  'isha',
];
const List<String> _prayerStatuses = [
  'mosque_on_time',
  'home_on_time',
  'late',
  'not_performed',
];
const List<String> _memorizationStatuses = [
  'in_progress',
  'memorized',
  'needs_revision',
];
const List<String> _quranSessionTypes = [
  'memorization',
  'revision',
  'recitation',
  'reading',
  'listening',
];

/// Function-calling schema exposed to the on-device qwen2.5:1.5b model.
/// Only reviewable local data edits are exposed — no arbitrary code or SQL.
List<Map<String, dynamic>> assistantToolSchemas() => [
      _tool(
        'create_calendar_event',
        'Create a new calendar event or timed work block.',
        {
          'title': _prop('Event title'),
          'date': _prop('Date as YYYY-MM-DD, "today", or "tomorrow"'),
          'start_time': _prop('Start time as HH:MM (24h)'),
          'end_time': _prop('End time as HH:MM (24h)'),
          'category': _prop('Category', enumValues: _eventCategories),
          'location': _prop('Optional location'),
          'description': _prop('Optional description'),
          'is_all_day': _prop('All-day event', type: 'boolean'),
        },
        required: ['title', 'date'],
      ),
      _tool(
        'update_calendar_event',
        'Edit an existing calendar event identified by its id or matching title.',
        {
          'event_id': _prop('Event id or exact title from the context snapshot'),
          'title': _prop('New title'),
          'date': _prop('New date as YYYY-MM-DD, "today", or "tomorrow"'),
          'start_time': _prop('New start time as HH:MM (24h)'),
          'end_time': _prop('New end time as HH:MM (24h)'),
          'category': _prop('New category', enumValues: _eventCategories),
          'location': _prop('New location'),
          'description': _prop('New description'),
          'is_all_day': _prop('All-day flag', type: 'boolean'),
        },
        required: ['event_id'],
      ),
      _tool(
        'delete_calendar_event',
        'Delete a calendar event by id or matching title.',
        {'event_id': _prop('Event id or exact title from the context snapshot')},
        required: ['event_id'],
      ),
      _tool(
        'create_task',
        'Create a new operational task.',
        {
          'title': _prop('Task title'),
          'due_date': _prop('Due date as YYYY-MM-DD, "today", or "tomorrow"'),
          'due_time': _prop('Due time as HH:MM (24h)'),
          'priority': _prop('Priority', enumValues: _priorities),
          'notes': _prop('Optional notes'),
        },
        required: ['title'],
      ),
      _tool(
        'update_task',
        'Edit an existing task by id or matching title.',
        {
          'task_id': _prop('Task id or matching title from the context snapshot'),
          'title': _prop('New title'),
          'due_date': _prop('New due date as YYYY-MM-DD, "today", or "tomorrow"'),
          'due_time': _prop('New due time as HH:MM (24h)'),
          'priority': _prop('New priority', enumValues: _priorities),
          'status': _prop('New status', enumValues: _taskStatuses),
          'notes': _prop('New notes'),
          'clear_due_date': _prop('Remove the due date', type: 'boolean'),
        },
        required: ['task_id'],
      ),
      _tool(
        'delete_task',
        'Delete a task by id or matching title.',
        {'task_id': _prop('Task id or matching title from the context snapshot')},
        required: ['task_id'],
      ),
      _tool(
        'create_habit',
        'Create a new recurring habit.',
        {
          'name': _prop('Habit name'),
          'description': _prop('Optional description'),
          'cadence': _prop('Cadence', enumValues: _habitCadences),
          'target_per_period': _prop('Target count per period', type: 'integer'),
        },
        required: ['name'],
      ),
      _tool(
        'set_habit_completion',
        'Mark a habit completed or incomplete for a specific date.',
        {
          'habit_id': _prop('Habit id or matching name from the context snapshot'),
          'date': _prop('Date as YYYY-MM-DD, "today", or "yesterday"'),
          'completed': _prop('Whether it was completed', type: 'boolean'),
          'note': _prop('Optional note'),
        },
        required: ['habit_id', 'date', 'completed'],
      ),
      _tool(
        'delete_habit',
        'Delete a habit by id or matching name.',
        {'habit_id': _prop('Habit id or matching name from the context snapshot')},
        required: ['habit_id'],
      ),
      _tool(
        'set_prayer_log',
        'Record or correct a daily prayer status.',
        {
          'date': _prop('Date as YYYY-MM-DD, "today", or "yesterday"'),
          'prayer_name': _prop('Prayer', enumValues: _prayerNames),
          'status': _prop('Status', enumValues: _prayerStatuses),
          'note': _prop('Optional note'),
        },
        required: ['date', 'prayer_name', 'status'],
      ),
      _tool(
        'clear_prayer_log',
        'Clear a prayer log entry for a date and prayer.',
        {
          'date': _prop('Date as YYYY-MM-DD, "today", or "yesterday"'),
          'prayer_name': _prop('Prayer', enumValues: _prayerNames),
        },
        required: ['date', 'prayer_name'],
      ),
      _tool(
        'add_quran_passage',
        'Add a Quran memorization passage with verse range.',
        {
          'surah_number': _prop('Surah number 1-114', type: 'integer'),
          'ayah_from': _prop('First ayah', type: 'integer'),
          'ayah_to': _prop('Last ayah', type: 'integer'),
          'status': _prop('Status', enumValues: _memorizationStatuses),
          'notes': _prop('Optional notes'),
          'interval_days': _prop('Revision interval in days', type: 'integer'),
        },
        required: ['surah_number', 'ayah_from', 'ayah_to'],
      ),
      _tool(
        'update_quran_passage',
        'Update the status or notes of an existing Quran passage.',
        {
          'passage_id':
              _prop('Passage id or matching label from the context snapshot'),
          'status': _prop('New status', enumValues: _memorizationStatuses),
          'notes': _prop('New notes'),
        },
        required: ['passage_id'],
      ),
      _tool(
        'delete_quran_passage',
        'Remove a Quran passage by id or matching label.',
        {
          'passage_id':
              _prop('Passage id or matching label from the context snapshot'),
        },
        required: ['passage_id'],
      ),
      _tool(
        'log_quran_session',
        'Log a completed Quran activity session.',
        {
          'session_type': _prop('Activity type', enumValues: _quranSessionTypes),
          'surah_number': _prop('Surah number 1-114', type: 'integer'),
          'ayah_from': _prop('First ayah', type: 'integer'),
          'ayah_to': _prop('Last ayah', type: 'integer'),
          'duration_minutes': _prop('Duration in minutes', type: 'integer'),
          'notes': _prop('Optional notes'),
        },
        required: ['session_type'],
      ),
    ];

/// Parses "today", "tomorrow", "yesterday", or YYYY-MM-DD / ISO timestamps
/// into a local calendar date.
DateTime? parseAssistantDate(Object? raw, {required DateTime now}) {
  if (raw == null) return null;
  final text = '$raw'.trim().toLowerCase();
  if (text.isEmpty) return null;
  final today = DateTime(now.year, now.month, now.day);
  return switch (text) {
    'today' => today,
    'tomorrow' => today.add(const Duration(days: 1)),
    'yesterday' => today.subtract(const Duration(days: 1)),
    _ => DateTime.tryParse(text)?.toLocal(),
  };
}

/// Parses an HH:MM local time, returning minutes since midnight.
int? parseAssistantTimeMinutes(Object? raw) {
  if (raw == null) return null;
  final match = RegExp(r'^(\d{1,2}):(\d{2})$').firstMatch('$raw'.trim());
  if (match == null) return null;
  final hour = int.tryParse(match.group(1)!);
  final minute = int.tryParse(match.group(2)!);
  if (hour == null || minute == null) return null;
  if (hour > 23 || minute > 59) return null;
  return hour * 60 + minute;
}

DateTime? combineDateAndTime(
  Object? dateRaw,
  Object? timeRaw, {
  required DateTime now,
}) {
  final date = parseAssistantDate(dateRaw, now: now);
  if (date == null) return null;
  final minutes = parseAssistantTimeMinutes(timeRaw);
  return minutes == null
      ? date
      : DateTime(date.year, date.month, date.day, minutes ~/ 60, minutes % 60);
}

int? asInt(Object? raw) => switch (raw) {
      int() => raw,
      num() => raw.toInt(),
      String() => int.tryParse(raw.trim()),
      _ => null,
    };

bool asBool(Object? raw, {bool fallback = false}) => switch (raw) {
      bool() => raw,
      String() => raw.trim().toLowerCase() == 'true',
      _ => fallback,
    };

String? asString(Object? raw) {
  if (raw == null) return null;
  final text = '$raw'.trim();
  return text.isEmpty ? null : text;
}
