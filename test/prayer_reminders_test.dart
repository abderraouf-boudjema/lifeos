import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lifeos/core/services/notification_service.dart';
import 'package:lifeos/features/prayer/domain/prayer_models.dart';

void main() {
  const paris = PrayerLocationPreferences(
    latitude: 48.8566,
    longitude: 2.3522,
    locationLabel: 'Paris',
    fajrAngle: 18.0,
    ishaAngle: 17.0,
  );

  test('buildPrayerReminderPlan applies reminderOffsetMinutes and skips past times', () {
    // Choose a moment after Fajr (midday on winter solstice).
    final nowLocal = DateTime(2026, 12, 21, 13, 0);
    const settings = [
      PrayerTimeSetting(
        id: 's1',
        prayerName: PrayerName.fajr,
        scheduledTime: '--:--',
        reminderEnabled: true,
        reminderOffsetMinutes: 10,
      ),
      PrayerTimeSetting(
        id: 's2',
        prayerName: PrayerName.maghrib,
        scheduledTime: '17:00',
        reminderEnabled: true,
        reminderOffsetMinutes: 15,
        isManualOverride: true,
      ),
      PrayerTimeSetting(
        id: 's3',
        prayerName: PrayerName.isha,
        scheduledTime: '--:--',
        reminderEnabled: false,
        reminderOffsetMinutes: 0,
      ),
    ];

    final plan = NotificationService.buildPrayerReminderPlan(
      prefs: paris,
      settings: settings,
      nowLocal: nowLocal,
      daysAhead: 3,
      utcOffset: const Duration(hours: 1),
    );

    // Day 0 Fajr is already past; Day 1 & Day 2 Fajr are future (2 entries).
    // Day 0, 1, 2 Maghrib are all future (3 entries).
    // Isha is disabled (0 entries).
    expect(plan, hasLength(5));

    // Verify deterministic unique IDs.
    expect(plan.map((p) => p.id).toSet(), hasLength(5));

    // Verify manual override + 15-min offset for Maghrib.
    final maghribToday = plan.firstWhere(
      (p) =>
          p.prayerName == PrayerName.maghrib &&
          p.prayerTime.day == 21,
    );
    expect(maghribToday.prayerTime, DateTime(2026, 12, 21, 17, 0));
    expect(maghribToday.triggerAt, DateTime(2026, 12, 21, 16, 45));

    // Verify calculated Fajr offset is applied.
    for (final fajr in plan.where((p) => p.prayerName == PrayerName.fajr)) {
      expect(
        fajr.prayerTime.difference(fajr.triggerAt),
        const Duration(minutes: 10),
      );
      expect(fajr.triggerAt.isAfter(nowLocal), isTrue);
    }
  });

  test('Linux desktop returns honest unsupported message', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);

    final service = NotificationService();
    expect(service.supportsScheduling, isFalse);
    final msg = await service.schedulePrayerReminders(
      prefs: paris,
      settings: const [],
      nowLocal: DateTime(2026, 12, 21, 10, 0),
    );
    expect(msg.toLowerCase(), contains('not supported'));
    expect(msg.toLowerCase(), contains('linux'));
  });
}
