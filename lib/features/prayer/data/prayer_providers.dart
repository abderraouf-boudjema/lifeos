import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/database_provider.dart';
import '../../../core/services/core_providers.dart';
import '../../../core/utils/date_key.dart';
import '../domain/prayer_models.dart';
import '../domain/prayer_repository.dart';
import '../domain/prayer_time_calculator.dart';
import 'drift_prayer_repository.dart';

final prayerRepositoryProvider = Provider<PrayerRepository>((ref) {
  return DriftPrayerRepository(ref.watch(appDatabaseProvider));
});

final prayerLogsForDateProvider =
    StreamProvider.family<List<PrayerLogEntry>, String>((ref, dateKey) {
      return ref.watch(prayerRepositoryProvider).watchLogsForDate(dateKey);
    });

final prayerLogsRangeProvider =
    StreamProvider.family<List<PrayerLogEntry>, ({String start, String end})>((
      ref,
      range,
    ) {
      return ref
          .watch(prayerRepositoryProvider)
          .watchLogsInRange(startDateKey: range.start, endDateKey: range.end);
    });

final todayPrayerLogsProvider = StreamProvider<List<PrayerLogEntry>>((ref) {
  final today = formatDateKey(ref.watch(clockProvider).nowUtc().toLocal());
  return ref.watch(prayerRepositoryProvider).watchLogsForDate(today);
});

final prayerRecentLogsProvider = StreamProvider<List<PrayerLogEntry>>((ref) {
  return ref.watch(prayerRepositoryProvider).watchRecentLogs();
});

final prayerSettingsProvider = StreamProvider<List<PrayerTimeSetting>>((ref) {
  return ref.watch(prayerRepositoryProvider).watchSettings();
});

final prayerLocationPreferencesProvider =
    StreamProvider<PrayerLocationPreferences>((ref) {
      return ref.watch(prayerRepositoryProvider).watchLocationPreferences();
    });

/// Resolves calculated or manually overridden prayer times for a local [date].
final resolvedPrayerTimesProvider =
    Provider.family<Map<PrayerName, ResolvedPrayerTime>, DateTime>((
      ref,
      date,
    ) {
      final prefs =
          ref.watch(prayerLocationPreferencesProvider).value ??
          const PrayerLocationPreferences();
      final settings = ref.watch(prayerSettingsProvider).value ?? const [];
      return PrayerTimeCalculator.resolveAll(
        localDate: date,
        prefs: prefs,
        settings: settings,
      );
    });
