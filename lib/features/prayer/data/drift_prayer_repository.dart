import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart';
import '../domain/prayer_models.dart';
import '../domain/prayer_repository.dart';

class DriftPrayerRepository implements PrayerRepository {
  DriftPrayerRepository(this._db);

  final AppDatabase _db;

  @override
  Stream<List<PrayerLogEntry>> watchLogsForDate(String dateKey) {
    final query = _db.select(_db.prayerLogs)
      ..where((t) => t.prayerDate.equals(dateKey) & t.deletedAt.isNull());
    return query.watch().map((rows) => rows.map(_mapLog).toList());
  }

  @override
  Stream<List<PrayerLogEntry>> watchLogsInRange({
    required String startDateKey,
    required String endDateKey,
  }) {
    final query = _db.select(_db.prayerLogs)
      ..where(
        (t) =>
            t.deletedAt.isNull() &
            t.prayerDate.isBiggerOrEqualValue(startDateKey) &
            t.prayerDate.isSmallerOrEqualValue(endDateKey),
      )
      ..orderBy([(t) => OrderingTerm.desc(t.prayerDate)]);
    return query.watch().map((rows) => rows.map(_mapLog).toList());
  }

  @override
  Stream<List<PrayerLogEntry>> watchRecentLogs({int limit = 100}) {
    final query = _db.select(_db.prayerLogs)
      ..where((t) => t.deletedAt.isNull())
      ..orderBy([
        (t) => OrderingTerm.desc(t.prayerDate),
        (t) => OrderingTerm.desc(t.recordedAt),
      ])
      ..limit(limit);
    return query.watch().map((rows) => rows.map(_mapLog).toList());
  }

  @override
  Stream<List<PrayerTimeSetting>> watchSettings() {
    final query = _db.select(_db.prayerSettings)
      ..where((t) => t.deletedAt.isNull());
    return query.watch().map((rows) {
      final byName = <PrayerName, PrayerTimeSetting>{
        for (final row in rows)
          PrayerName.fromDbValue(row.prayerName): _mapSetting(row),
      };
      return PrayerName.values
          .map(
            (name) =>
                byName[name] ??
                PrayerTimeSetting(
                  id: 'default-${name.dbValue}',
                  prayerName: name,
                  scheduledTime: name.defaultLocalTime,
                  reminderEnabled: false,
                  reminderOffsetMinutes: 0,
                ),
          )
          .toList(growable: false);
    });
  }

  @override
  Future<void> upsertPrayerLog({
    required String id,
    required String dateKey,
    required PrayerName prayerName,
    required PrayerStatus status,
    String? note,
    required DateTime now,
  }) async {
    final utcNow = now.toUtc();
    final trimmedNote = note?.trim();
    final existing =
        await (_db.select(_db.prayerLogs)..where(
              (t) =>
                  t.prayerDate.equals(dateKey) &
                  t.prayerName.equals(prayerName.dbValue),
            ))
            .getSingleOrNull();

    if (existing == null) {
      await _db
          .into(_db.prayerLogs)
          .insert(
            PrayerLogsCompanion.insert(
              id: id,
              prayerDate: dateKey,
              prayerName: prayerName.dbValue,
              status: status.dbValue,
              note: Value(
                trimmedNote == null || trimmedNote.isEmpty ? null : trimmedNote,
              ),
              recordedAt: utcNow,
              createdAt: utcNow,
              updatedAt: utcNow,
            ),
          );
    } else {
      await (_db.update(
        _db.prayerLogs,
      )..where((t) => t.id.equals(existing.id))).write(
        PrayerLogsCompanion(
          status: Value(status.dbValue),
          note: note == null
              ? const Value.absent()
              : Value(trimmedNote!.isEmpty ? null : trimmedNote),
          recordedAt: Value(utcNow),
          deletedAt: const Value(null),
          updatedAt: Value(utcNow),
        ),
      );
    }
  }

  @override
  Future<void> clearPrayerLog({
    required String dateKey,
    required PrayerName prayerName,
    required DateTime now,
  }) async {
    final utcNow = now.toUtc();
    await (_db.update(_db.prayerLogs)..where(
          (t) =>
              t.prayerDate.equals(dateKey) &
              t.prayerName.equals(prayerName.dbValue),
        ))
        .write(
          PrayerLogsCompanion(
            deletedAt: Value(utcNow),
            updatedAt: Value(utcNow),
          ),
        );
  }

  @override
  Future<void> upsertPrayerSetting({
    required String id,
    required PrayerName prayerName,
    required String scheduledTime,
    required bool reminderEnabled,
    required int reminderOffsetMinutes,
    required DateTime now,
  }) async {
    final utcNow = now.toUtc();
    final existing = await (_db.select(
      _db.prayerSettings,
    )..where((t) => t.prayerName.equals(prayerName.dbValue))).getSingleOrNull();

    if (existing == null) {
      await _db
          .into(_db.prayerSettings)
          .insert(
            PrayerSettingsCompanion.insert(
              id: id,
              prayerName: prayerName.dbValue,
              scheduledTime: scheduledTime,
              reminderEnabled: Value(reminderEnabled),
              reminderOffsetMinutes: Value(reminderOffsetMinutes),
              createdAt: utcNow,
              updatedAt: utcNow,
            ),
          );
    } else {
      await (_db.update(
        _db.prayerSettings,
      )..where((t) => t.id.equals(existing.id))).write(
        PrayerSettingsCompanion(
          scheduledTime: Value(scheduledTime),
          reminderEnabled: Value(reminderEnabled),
          reminderOffsetMinutes: Value(reminderOffsetMinutes),
          deletedAt: const Value(null),
          updatedAt: Value(utcNow),
        ),
      );
    }
  }

  PrayerLogEntry _mapLog(PrayerLogRow row) => PrayerLogEntry(
    id: row.id,
    prayerDate: row.prayerDate,
    prayerName: PrayerName.fromDbValue(row.prayerName),
    status: PrayerStatus.fromDbValue(row.status),
    note: row.note,
    recordedAt: row.recordedAt,
  );

  PrayerTimeSetting _mapSetting(PrayerSettingRow row) => PrayerTimeSetting(
    id: row.id,
    prayerName: PrayerName.fromDbValue(row.prayerName),
    scheduledTime: row.scheduledTime,
    reminderEnabled: row.reminderEnabled,
    reminderOffsetMinutes: row.reminderOffsetMinutes,
  );
}
