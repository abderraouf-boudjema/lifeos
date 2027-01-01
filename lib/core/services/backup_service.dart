import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../database/app_database.dart';
import '../database/database_provider.dart';
import 'core_providers.dart';

class BackupException implements Exception {
  const BackupException(this.message);

  final String message;

  @override
  String toString() => message;
}

class BackupSummary {
  const BackupSummary({
    required this.schemaVersion,
    required this.exportedAt,
    required this.totalRows,
    required this.tableCounts,
  });

  final int schemaVersion;
  final DateTime exportedAt;
  final int totalRows;
  final Map<String, int> tableCounts;
}

/// Manual, versioned local backup and restore service.
///
/// Covers every normalized SQLite table in FK-safe order and validates schema
/// compatibility before modifying local data. Encrypted backup archives and
/// SQLCipher storage are planned for a future security hardening pass.
class BackupService {
  const BackupService(this._db);

  static const String formatId = 'lifeos-backup';
  static const int backupFormatVersion = 1;

  /// Ordered so parent tables are inserted before child tables that reference them.
  static const List<String> tablesInInsertOrder = <String>[
    'life_areas',
    'goals',
    'goal_metrics',
    'goal_versions',
    'monthly_reviews',
    'goal_change_requests',
    'projects',
    'tasks',
    'habits',
    'habit_logs',
    'calendar_events',
    'study_subjects',
    'study_sessions',
    'study_pauses',
    'study_preferences',
    'study_forest_trees',
    'audio_favorites',
    'audio_playback_history',
    'audio_preferences',
    'audit_logs',
    'sync_outbox',
    'prayer_logs',
    'prayer_settings',
    'academic_subjects',
    'academic_resources',
    'study_plans',
    'academic_notes',
    'academic_note_links',
    'quran_progress',
    'quran_revision_logs',
    'quran_targets',
    'quran_reading_logs',
    'quran_sessions',
    'quran_revision_history',
    'quran_preferences',
    'health_appointments',
    'health_medications',
    'health_records',
    'health_tasks',
    'quick_capture_items',
    'dashboard_layouts',
    'study_worlds',
    'study_regions',
    'study_topics',
    'mastery_records',
    'study_goals',
    'study_events',
    'xp_ledger',
    'user_achievements',
    'tree_growth_events',
    'knowledge_relations',
    'study_space_items',
    'project_milestones',
    'backup_records',
    'app_notifications',
    'fitness_activities',
    'running_activities',
    'running_splits',
    'gps_points',
    'running_routes',
    'training_plans',
    'planned_workouts',
    'training_feedbacks',
    'personal_records',
    'exercises',
    'workout_templates',
    'exercise_sets',
    'body_metrics',
    'recovery_entries',
    'fitness_goals',
  ];

  final AppDatabase _db;

  /// Exports the entire local SQLite database as a versioned JSON document.
  Future<({String json, BackupSummary summary})> exportBackup({
    required DateTime nowUtc,
  }) async {
    final tablesPayload = <String, List<Map<String, Object?>>>{};
    final counts = <String, int>{};
    var total = 0;

    for (final table in tablesInInsertOrder) {
      final rows = await _db.customSelect('SELECT * FROM $table').get();
      final list = rows
          .map((row) => Map<String, Object?>.from(row.data))
          .toList();
      tablesPayload[table] = list;
      counts[table] = list.length;
      total += list.length;
    }

    final envelope = <String, Object?>{
      'format': formatId,
      'backupVersion': backupFormatVersion,
      'schemaVersion': _db.schemaVersion,
      'app': 'LifeOS',
      'exportedAt': nowUtc.toUtc().toIso8601String(),
      'tables': tablesPayload,
    };

    return (
      json: const JsonEncoder.withIndent('  ').convert(envelope),
      summary: BackupSummary(
        schemaVersion: _db.schemaVersion,
        exportedAt: nowUtc.toUtc(),
        totalRows: total,
        tableCounts: counts,
      ),
    );
  }

  /// Validates and restores a backup JSON document atomically.
  ///
  /// Temporarily drops Goal Locking triggers inside the transaction so an
  /// existing database can be cleanly replaced, then unconditionally reinstalls
  /// all triggers before committing. Foreign keys remain enforced throughout
  /// because tables are cleared in reverse dependency order and inserted in
  /// parent-first order.
  Future<BackupSummary> restoreBackup(String rawJson) async {
    final Object? decoded;
    try {
      decoded = jsonDecode(rawJson);
    } on FormatException catch (e) {
      throw BackupException('Invalid JSON backup: ${e.message}');
    }

    if (decoded is! Map<String, Object?>) {
      throw const BackupException('Backup root must be a JSON object.');
    }

    if (decoded['format'] != formatId) {
      throw const BackupException(
        'Unrecognized backup format. Expected a LifeOS backup file.',
      );
    }

    final schemaVersion = decoded['schemaVersion'];
    if (schemaVersion is! int || schemaVersion < 1) {
      throw const BackupException('Backup is missing a valid schemaVersion.');
    }
    if (schemaVersion > _db.schemaVersion) {
      throw BackupException(
        'Backup schema version ($schemaVersion) is newer than this app '
        '(${_db.schemaVersion}). Update LifeOS before restoring.',
      );
    }

    final tablesRaw = decoded['tables'];
    if (tablesRaw is! Map<String, Object?>) {
      throw const BackupException('Backup is missing the tables section.');
    }

    final exportedAtRaw = decoded['exportedAt'];
    final exportedAt = exportedAtRaw is String
        ? DateTime.tryParse(exportedAtRaw)?.toUtc() ?? DateTime.now().toUtc()
        : DateTime.now().toUtc();

    final counts = <String, int>{};
    var total = 0;

    final allowedColumnsByTable = <String, Set<String>>{};
    for (final table in tablesInInsertOrder) {
      final infoRows = await _db
          .customSelect('PRAGMA table_info($table)')
          .get();
      allowedColumnsByTable[table] = {
        for (final row in infoRows) row.read<String>('name'),
      };
    }

    await _db.transaction(() async {
      await _db.dropGoalLockingTriggersForRestore();

      try {
        for (final table in tablesInInsertOrder.reversed) {
          await _db.customStatement('DELETE FROM $table');
        }

        for (final table in tablesInInsertOrder) {
          final rawRows = tablesRaw[table];
          if (rawRows == null) {
            counts[table] = 0;
            continue;
          }
          if (rawRows is! List) {
            throw BackupException('Invalid row list for table "$table".');
          }

          final allowedColumns = allowedColumnsByTable[table]!;
          for (final rawRow in rawRows) {
            if (rawRow is! Map<String, Object?> || rawRow.isEmpty) {
              throw BackupException('Invalid row entry in table "$table".');
            }
            final columns = rawRow.keys.toList(growable: false);
            for (final col in columns) {
              if (!allowedColumns.contains(col)) {
                throw BackupException(
                  'Unknown column "$col" in table "$table".',
                );
              }
            }
            final placeholders = List.filled(columns.length, '?').join(', ');
            final variables = columns
                .map((col) => _toVariable(rawRow[col]))
                .toList(growable: false);

            await _db.customStatement(
              'INSERT INTO $table (${columns.join(', ')}) '
              'VALUES ($placeholders)',
              variables,
            );
          }

          counts[table] = rawRows.length;
          total += rawRows.length;
        }
      } finally {
        await _db.installGoalLockingTriggers();
      }
    });

    return BackupSummary(
      schemaVersion: schemaVersion,
      exportedAt: exportedAt,
      totalRows: total,
      tableCounts: counts,
    );
  }

  static Object? _toVariable(Object? value) {
    if (value == null) return null;
    if (value is bool) return value ? 1 : 0;
    return value;
  }
}

final backupServiceProvider = Provider<BackupService>((ref) {
  return BackupService(ref.watch(appDatabaseProvider));
});

final backupNowProvider = Provider<DateTime Function()>((ref) {
  final clock = ref.watch(clockProvider);
  return clock.nowUtc;
});
