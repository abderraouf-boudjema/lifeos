import 'package:flutter/foundation.dart';

/// The five daily Islamic prayers in chronological order.
enum PrayerName {
  fajr('fajr', 'Fajr'),
  dhuhr('dhuhr', 'Dhuhr'),
  asr('asr', 'Asr'),
  maghrib('maghrib', 'Maghrib'),
  isha('isha', 'Isha');

  const PrayerName(this.dbValue, this.label);

  final String dbValue;
  final String label;

  static PrayerName fromDbValue(String value) {
    return PrayerName.values.firstWhere(
      (p) => p.dbValue == value,
      orElse: () => PrayerName.fajr,
    );
  }
}

/// Respectful, clear completion statuses for each daily prayer.
enum PrayerStatus {
  mosqueOnTime('mosque_on_time', 'At the mosque, on time'),
  homeOnTime('home_on_time', 'At home, on time'),
  late('late', 'Late'),
  notPerformed('not_performed', 'Not performed');

  const PrayerStatus(this.dbValue, this.label);

  final String dbValue;
  final String label;

  static PrayerStatus fromDbValue(String value) {
    return PrayerStatus.values.firstWhere(
      (s) => s.dbValue == value,
      orElse: () => PrayerStatus.notPerformed,
    );
  }
}

@immutable
class PrayerLogEntry {
  const PrayerLogEntry({
    required this.id,
    required this.prayerDate,
    required this.prayerName,
    required this.status,
    required this.recordedAt,
    this.note,
  });

  /// Calendar date key in `YYYY-MM-DD`.
  final String prayerDate;
  final String id;
  final PrayerName prayerName;
  final PrayerStatus status;
  final String? note;
  final DateTime recordedAt;
}

@immutable
class PrayerLocationPreferences {
  const PrayerLocationPreferences({
    this.latitude,
    this.longitude,
    this.locationLabel,
    this.fajrAngle = 18.0,
    this.ishaAngle = 17.0,
  });

  final double? latitude;
  final double? longitude;
  final String? locationLabel;
  final double fajrAngle;
  final double ishaAngle;

  bool get hasLocation =>
      latitude != null &&
      longitude != null &&
      latitude! >= -90 &&
      latitude! <= 90 &&
      longitude! >= -180 &&
      longitude! <= 180;
}

@immutable
class PrayerTimeSetting {
  const PrayerTimeSetting({
    required this.id,
    required this.prayerName,
    required this.scheduledTime,
    required this.reminderEnabled,
    required this.reminderOffsetMinutes,
    this.adjustmentMinutes = 0,
    this.isManualOverride = false,
  });

  final String id;
  final PrayerName prayerName;

  /// Local 24-hour time string (`HH:mm`). Used directly when [isManualOverride] is true.
  final String scheduledTime;
  final bool reminderEnabled;
  final int reminderOffsetMinutes;

  /// Per-prayer minute adjustment added to offline calculated time.
  final int adjustmentMinutes;

  /// True when the user explicitly overrode the calculated time (or migrated from pre-v8).
  final bool isManualOverride;
}

/// Effective prayer time resolved from manual override or offline calculation.
@immutable
class ResolvedPrayerTime {
  const ResolvedPrayerTime({
    required this.prayerName,
    required this.formattedTime,
    required this.localDateTime,
    required this.isManualOverride,
    required this.isCalculated,
    required this.adjustmentMinutes,
  });

  final PrayerName prayerName;
  final String formattedTime;
  final DateTime? localDateTime;
  final bool isManualOverride;
  final bool isCalculated;
  final int adjustmentMinutes;
}

/// Status breakdown for a weekly or monthly window (no punitive streaks).
@immutable
class PrayerPeriodStats {
  const PrayerPeriodStats({
    required this.daysInPeriod,
    required this.mosqueOnTime,
    required this.homeOnTime,
    required this.late,
    required this.notPerformed,
  });

  final int daysInPeriod;
  final int mosqueOnTime;
  final int homeOnTime;
  final int late;
  final int notPerformed;

  int get totalExpected => daysInPeriod * PrayerName.values.length;
  int get totalLogged => mosqueOnTime + homeOnTime + late + notPerformed;
  int get unlogged => (totalExpected - totalLogged).clamp(0, totalExpected);
  int get performedCount => mosqueOnTime + homeOnTime + late;
  int get onTimeCount => mosqueOnTime + homeOnTime;

  static PrayerPeriodStats fromLogs(
    Iterable<PrayerLogEntry> logs, {
    required int daysInPeriod,
  }) {
    var mosque = 0;
    var home = 0;
    var lateCount = 0;
    var missed = 0;
    for (final log in logs) {
      switch (log.status) {
        case PrayerStatus.mosqueOnTime:
          mosque++;
        case PrayerStatus.homeOnTime:
          home++;
        case PrayerStatus.late:
          lateCount++;
        case PrayerStatus.notPerformed:
          missed++;
      }
    }
    return PrayerPeriodStats(
      daysInPeriod: daysInPeriod,
      mosqueOnTime: mosque,
      homeOnTime: home,
      late: lateCount,
      notPerformed: missed,
    );
  }
}
