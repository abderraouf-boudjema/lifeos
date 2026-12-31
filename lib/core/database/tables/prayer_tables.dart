import 'package:drift/drift.dart';

import 'table_mixins.dart';

/// Private local records for the five daily Islamic prayers.
///
/// Uses a timezone-safe `YYYY-MM-DD` date key combined with `prayer_name`
/// so records can be cleanly logged or corrected at any time without
/// duplicate rows per prayer per day.
@DataClassName('PrayerLogRow')
@TableIndex(
  name: 'idx_prayer_logs_date_name',
  columns: {#prayerDate, #prayerName},
  unique: true,
)
@TableIndex(name: 'idx_prayer_logs_date', columns: {#prayerDate})
@TableIndex(name: 'idx_prayer_logs_deleted_at', columns: {#deletedAt})
class PrayerLogs extends Table with SyncableTable {
  /// Local calendar date in `YYYY-MM-DD` format.
  TextColumn get prayerDate => text().withLength(min: 10, max: 10)();

  /// `fajr`, `dhuhr`, `asr`, `maghrib`, `isha`.
  TextColumn get prayerName => text()();

  /// `mosque_on_time`, `home_on_time`, `late`, `not_performed`.
  TextColumn get status => text()();

  TextColumn get note => text().nullable()();
  DateTimeColumn get recordedAt => dateTime()();
}

/// Offline local prayer-time schedule and optional reminder preference.
@DataClassName('PrayerSettingRow')
@TableIndex(
  name: 'idx_prayer_settings_name',
  columns: {#prayerName},
  unique: true,
)
class PrayerSettings extends Table with SyncableTable {
  /// `fajr`, `dhuhr`, `asr`, `maghrib`, `isha`.
  TextColumn get prayerName => text()();

  /// Local 24-hour time string in `HH:mm` format (used for manual overrides).
  TextColumn get scheduledTime => text().withLength(min: 5, max: 5)();

  /// Per-prayer offset in minutes applied to calculated times (-120..+120).
  IntColumn get adjustmentMinutes =>
      integer().withDefault(const Constant(0))();

  /// When true, [scheduledTime] overrides offline astronomical calculation.
  BoolColumn get isManualOverride =>
      boolean().withDefault(const Constant(false))();

  /// Optional reminder preference.
  BoolColumn get reminderEnabled =>
      boolean().withDefault(const Constant(false))();

  /// Minutes before scheduled time to remind (0 = at prayer time).
  IntColumn get reminderOffsetMinutes =>
      integer().withDefault(const Constant(0))();
}

/// Single-row local location and calculation angles for offline prayer times.
@DataClassName('PrayerPreferenceRow')
@TableIndex(name: 'idx_prayer_preferences_deleted_at', columns: {#deletedAt})
class PrayerPreferences extends Table with SyncableTable {
  RealColumn get latitude => real().nullable()();
  RealColumn get longitude => real().nullable()();
  TextColumn get locationLabel => text().nullable()();

  /// Twilight angles in degrees (defaults: Fajr 18° / Isha 17°).
  RealColumn get fajrAngle => real().withDefault(const Constant(18.0))();
  RealColumn get ishaAngle => real().withDefault(const Constant(17.0))();
}
