import 'package:adhan/adhan.dart';

import 'prayer_models.dart';

/// Pure offline astronomical prayer-time calculator backed by `adhan`.
///
/// Defaults to Fajr 18° / Isha 17° with per-prayer minute adjustments.
/// Manual overrides always take precedence over calculated times.
final class PrayerTimeCalculator {
  PrayerTimeCalculator._();

  static String formatHm(DateTime dt) {
    final l = dt.toLocal();
    return '${l.hour.toString().padLeft(2, '0')}:${l.minute.toString().padLeft(2, '0')}';
  }

  /// Parses `HH:mm` on the given local [date]. Returns null if invalid.
  static DateTime? parseTimeOnDate(DateTime date, String hhMm) {
    final parts = hhMm.split(':');
    if (parts.length != 2) return null;
    final h = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    if (h == null || m == null || h < 0 || h > 23 || m < 0 || m > 59) {
      return null;
    }
    return DateTime(date.year, date.month, date.day, h, m);
  }

  /// Calculates raw astronomical prayer times (local [DateTime]) for [localDate]
  /// using [prefs]. Returns an empty map if no valid location is set.
  ///
  /// When [utcOffset] is supplied (e.g. in deterministic tests), prayer times
  /// are shifted by that offset instead of the host machine timezone.
  static Map<PrayerName, DateTime> calculateForDate({
    required DateTime localDate,
    required PrayerLocationPreferences prefs,
    Duration? utcOffset,
  }) {
    if (!prefs.hasLocation) return const <PrayerName, DateTime>{};

    final coordinates = Coordinates(prefs.latitude!, prefs.longitude!);
    final params = CalculationParameters(
      fajrAngle: prefs.fajrAngle,
      ishaAngle: prefs.ishaAngle,
    )
      ..madhab = Madhab.shafi
      ..highLatitudeRule = HighLatitudeRule.middle_of_the_night;

    final components = DateComponents(
      localDate.year,
      localDate.month,
      localDate.day,
    );
    final times = utcOffset == null
        ? PrayerTimes(coordinates, components, params)
        : PrayerTimes(coordinates, components, params, utcOffset: utcOffset);

    DateTime normalize(DateTime dt) =>
        utcOffset == null ? dt.toLocal() : dt.toUtc().add(utcOffset);

    return <PrayerName, DateTime>{
      PrayerName.fajr: normalize(times.fajr),
      PrayerName.dhuhr: normalize(times.dhuhr),
      PrayerName.asr: normalize(times.asr),
      PrayerName.maghrib: normalize(times.maghrib),
      PrayerName.isha: normalize(times.isha),
    };
  }

  /// Resolves the effective display/reminder schedule for every prayer on [localDate].
  static Map<PrayerName, ResolvedPrayerTime> resolveAll({
    required DateTime localDate,
    required PrayerLocationPreferences prefs,
    required List<PrayerTimeSetting> settings,
    Duration? utcOffset,
  }) {
    final calculated = calculateForDate(
      localDate: localDate,
      prefs: prefs,
      utcOffset: utcOffset,
    );
    final byPrayer = {for (final s in settings) s.prayerName: s};
    final out = <PrayerName, ResolvedPrayerTime>{};

    for (final prayer in PrayerName.values) {
      final setting = byPrayer[prayer];
      final manual = setting?.isManualOverride ?? false;
      final adjustment = setting?.adjustmentMinutes ?? 0;

      if (manual && setting != null) {
        final dt = parseTimeOnDate(localDate, setting.scheduledTime);
        out[prayer] = ResolvedPrayerTime(
          prayerName: prayer,
          formattedTime: setting.scheduledTime,
          localDateTime: dt,
          isManualOverride: true,
          isCalculated: false,
          adjustmentMinutes: adjustment,
        );
        continue;
      }

      final baseCalc = calculated[prayer];
      if (baseCalc != null) {
        final adjusted = baseCalc.add(Duration(minutes: adjustment));
        out[prayer] = ResolvedPrayerTime(
          prayerName: prayer,
          formattedTime: formatHm(adjusted),
          localDateTime: adjusted,
          isManualOverride: false,
          isCalculated: true,
          adjustmentMinutes: adjustment,
        );
        continue;
      }

      out[prayer] = ResolvedPrayerTime(
        prayerName: prayer,
        formattedTime: '--:--',
        localDateTime: null,
        isManualOverride: false,
        isCalculated: false,
        adjustmentMinutes: adjustment,
      );
    }

    return out;
  }
}
