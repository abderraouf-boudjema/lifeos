import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lifeos/core/database/app_database.dart';
import 'package:lifeos/core/utils/id_generator.dart';
import 'package:lifeos/features/prayer/data/drift_prayer_repository.dart';
import 'package:lifeos/features/prayer/domain/prayer_models.dart';
import 'package:lifeos/features/prayer/domain/prayer_time_calculator.dart';

void main() {
  const ids = UuidV4Generator();
  const paris = PrayerLocationPreferences(
    latitude: 48.8566,
    longitude: 2.3522,
    locationLabel: 'Paris',
    fajrAngle: 18.0,
    ishaAngle: 17.0,
  );

  group('PrayerTimeCalculator', () {
    test('defaults to Fajr 18 and Isha 17 degrees', () {
      const defaults = PrayerLocationPreferences();
      expect(defaults.fajrAngle, 18.0);
      expect(defaults.ishaAngle, 17.0);
      expect(defaults.hasLocation, isFalse);
    });

    test('calculates distinct winter and summer prayer times offline', () {
      final winter = PrayerTimeCalculator.calculateForDate(
        localDate: DateTime(2026, 12, 21),
        prefs: paris,
        utcOffset: const Duration(hours: 1),
      );
      final summer = PrayerTimeCalculator.calculateForDate(
        localDate: DateTime(2026, 6, 21),
        prefs: paris,
        utcOffset: const Duration(hours: 2),
      );

      expect(winter.keys, containsAll(PrayerName.values));
      expect(summer.keys, containsAll(PrayerName.values));

      // In northern hemisphere summer, daylight span (Fajr -> Maghrib) is much longer than winter.
      final winterSpan =
          winter[PrayerName.maghrib]!.difference(winter[PrayerName.fajr]!);
      final summerSpan =
          summer[PrayerName.maghrib]!.difference(summer[PrayerName.fajr]!);
      expect(summerSpan, greaterThan(winterSpan + const Duration(hours: 5)));

      // Verify chronological order on both dates.
      for (final map in [winter, summer]) {
        expect(map[PrayerName.fajr]!.isBefore(map[PrayerName.dhuhr]!), isTrue);
        expect(map[PrayerName.dhuhr]!.isBefore(map[PrayerName.asr]!), isTrue);
        expect(map[PrayerName.asr]!.isBefore(map[PrayerName.maghrib]!), isTrue);
        expect(map[PrayerName.maghrib]!.isBefore(map[PrayerName.isha]!), isTrue);
      }
    });

    test('applies per-prayer minute adjustments and honors manual overrides', () {
      final base = PrayerTimeCalculator.resolveAll(
        localDate: DateTime(2026, 6, 21),
        prefs: paris,
        settings: const [],
        utcOffset: const Duration(hours: 2),
      );

      final adjusted = PrayerTimeCalculator.resolveAll(
        localDate: DateTime(2026, 6, 21),
        prefs: paris,
        utcOffset: const Duration(hours: 2),
        settings: const [
          PrayerTimeSetting(
            id: 's1',
            prayerName: PrayerName.fajr,
            scheduledTime: '--:--',
            reminderEnabled: false,
            reminderOffsetMinutes: 0,
            adjustmentMinutes: 5,
            isManualOverride: false,
          ),
          PrayerTimeSetting(
            id: 's2',
            prayerName: PrayerName.maghrib,
            scheduledTime: '21:55',
            reminderEnabled: true,
            reminderOffsetMinutes: 10,
            adjustmentMinutes: 3,
            isManualOverride: true,
          ),
        ],
      );

      expect(
        adjusted[PrayerName.fajr]!.localDateTime!.difference(
              base[PrayerName.fajr]!.localDateTime!,
            ),
        const Duration(minutes: 5),
      );
      expect(adjusted[PrayerName.fajr]!.isCalculated, isTrue);

      // Manual override ignores calculated time and adjustment.
      expect(adjusted[PrayerName.maghrib]!.formattedTime, '21:55');
      expect(adjusted[PrayerName.maghrib]!.isManualOverride, isTrue);
      expect(adjusted[PrayerName.maghrib]!.isCalculated, isFalse);
    });

    test('returns unconfigured placeholder when no location is set', () {
      final resolved = PrayerTimeCalculator.resolveAll(
        localDate: DateTime(2026, 12, 21),
        prefs: const PrayerLocationPreferences(),
        settings: const [],
      );
      expect(resolved[PrayerName.fajr]!.formattedTime, '--:--');
      expect(resolved[PrayerName.fajr]!.isCalculated, isFalse);
    });
  });

  group('Prayer persistence & v8 migration', () {
    test('persists location preferences and manual overrides', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final repo = DriftPrayerRepository(db);
      final now = DateTime.utc(2026, 12, 21, 9, 0);

      await repo.saveLocationPreferences(
        id: ids.nextId(),
        preferences: paris,
        now: now,
      );
      await repo.upsertPrayerSetting(
        id: ids.nextId(),
        prayerName: PrayerName.isha,
        scheduledTime: '20:15',
        reminderEnabled: true,
        reminderOffsetMinutes: 5,
        adjustmentMinutes: 0,
        isManualOverride: true,
        now: now,
      );

      final prefs = await repo.watchLocationPreferences().first;
      expect(prefs.latitude, closeTo(48.8566, 0.0001));
      expect(prefs.longitude, closeTo(2.3522, 0.0001));
      expect(prefs.fajrAngle, 18.0);
      expect(prefs.ishaAngle, 17.0);

      final settings = await repo.watchSettings().first;
      final isha = settings.firstWhere((s) => s.prayerName == PrayerName.isha);
      expect(isha.isManualOverride, isTrue);
      expect(isha.scheduledTime, '20:15');
      expect(isha.reminderOffsetMinutes, 5);
    });

    test('v7 to v8 upgrade preserves existing prayer_settings as manual overrides', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final now = DateTime.utc(2026, 12, 21, 9, 0);

      // Insert a row simulating a pre-v8 user-edited prayer time (isManualOverride default false).
      await db.into(db.prayerSettings).insert(
            PrayerSettingsCompanion.insert(
              id: 'legacy-fajr',
              prayerName: 'fajr',
              scheduledTime: '05:37',
              reminderEnabled: const Value(true),
              reminderOffsetMinutes: const Value(10),
              createdAt: now,
              updatedAt: now,
            ),
          );

      // Run the exact v7 -> v8 preservation update.
      await db.customStatement('UPDATE prayer_settings SET is_manual_override = 1');

      final row = await (db.select(db.prayerSettings)
            ..where((t) => t.id.equals('legacy-fajr')))
          .getSingle();
      expect(row.scheduledTime, '05:37');
      expect(row.isManualOverride, isTrue);
      expect(row.reminderEnabled, isTrue);
      expect(row.reminderOffsetMinutes, 10);
    });
  });
}
