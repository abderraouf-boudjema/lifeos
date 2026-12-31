import 'package:flutter/foundation.dart';

/// The five daily Islamic prayers in chronological order.
enum PrayerName {
  fajr('fajr', 'Fajr', '05:15'),
  dhuhr('dhuhr', 'Dhuhr', '12:45'),
  asr('asr', 'Asr', '15:45'),
  maghrib('maghrib', 'Maghrib', '18:00'),
  isha('isha', 'Isha', '19:30');

  const PrayerName(this.dbValue, this.label, this.defaultLocalTime);

  final String dbValue;
  final String label;
  final String defaultLocalTime;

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
class PrayerTimeSetting {
  const PrayerTimeSetting({
    required this.id,
    required this.prayerName,
    required this.scheduledTime,
    required this.reminderEnabled,
    required this.reminderOffsetMinutes,
  });

  final String id;
  final PrayerName prayerName;

  /// Local 24-hour time string (`HH:mm`).
  final String scheduledTime;
  final bool reminderEnabled;
  final int reminderOffsetMinutes;
}

/// Calm status breakdown for a weekly or monthly window (no punitive streaks).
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
