import 'prayer_models.dart';

/// Private, offline-first persistence contract for daily prayer tracking.
abstract interface class PrayerRepository {
  Stream<List<PrayerLogEntry>> watchLogsForDate(String dateKey);
  Stream<List<PrayerLogEntry>> watchLogsInRange({
    required String startDateKey,
    required String endDateKey,
  });
  Stream<List<PrayerLogEntry>> watchRecentLogs({int limit = 100});
  Stream<List<PrayerTimeSetting>> watchSettings();
  Stream<PrayerLocationPreferences> watchLocationPreferences();

  /// Inserts or updates (corrects) a prayer log for the given date & prayer.
  Future<void> upsertPrayerLog({
    required String id,
    required String dateKey,
    required PrayerName prayerName,
    required PrayerStatus status,
    String? note,
    required DateTime now,
  });

  /// Removes (soft-deletes) a prayer log so an accidental entry can be cleared.
  Future<void> clearPrayerLog({
    required String dateKey,
    required PrayerName prayerName,
    required DateTime now,
  });

  Future<void> upsertPrayerSetting({
    required String id,
    required PrayerName prayerName,
    required String scheduledTime,
    required bool reminderEnabled,
    required int reminderOffsetMinutes,
    int adjustmentMinutes = 0,
    bool isManualOverride = false,
    required DateTime now,
  });

  Future<void> saveLocationPreferences({
    required String id,
    required PrayerLocationPreferences preferences,
    required DateTime now,
  });
}
