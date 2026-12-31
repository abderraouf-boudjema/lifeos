import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../../features/prayer/domain/prayer_models.dart';
import '../../features/prayer/domain/prayer_time_calculator.dart';

/// A single planned local prayer reminder ready to hand to the OS scheduler.
@immutable
class PlannedPrayerReminder {
  const PlannedPrayerReminder({
    required this.id,
    required this.prayerName,
    required this.prayerTime,
    required this.triggerAt,
    required this.offsetMinutes,
  });

  final int id;
  final PrayerName prayerName;
  final DateTime prayerTime;
  final DateTime triggerAt;
  final int offsetMinutes;
}

/// Platform-aware notification service for opt-in prayer-time reminders.
///
/// Android schedules persistent local notifications using `zonedSchedule` with
/// boot-completed rescheduling. Linux and Web do not support reliable OS-level
/// background scheduling in this stack, so the service reports that honestly.
class NotificationService {
  NotificationService([FlutterLocalNotificationsPlugin? plugin])
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  static const int _baseReminderId = 1000;
  static const int _maxDaysAhead = 7;
  static const String _channelId = 'lifeos_prayer_reminders';
  static const String _channelName = 'Prayer reminders';

  final FlutterLocalNotificationsPlugin _plugin;
  bool _initialized = false;
  bool _tzInitialized = false;

  /// True only on platforms where persistent background scheduling works.
  bool get supportsScheduling =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  String get platformSupportNotice {
    if (kIsWeb) {
      return 'Scheduled reminders are not supported on Web. Your preferences are saved locally only.';
    }
    if (defaultTargetPlatform == TargetPlatform.linux) {
      return 'Scheduled reminders are not supported on Linux desktop. Your preferences are saved locally only.';
    }
    if (!supportsScheduling) {
      return 'Scheduled reminders are not supported on this platform. Your preferences are saved locally only.';
    }
    return 'Reminders are scheduled locally on Android and survive reboots.';
  }

  /// Pure-Dart planner computing upcoming prayer notifications across [daysAhead]
  /// days, applying `reminderOffsetMinutes` and skipping times already passed.
  static List<PlannedPrayerReminder> buildPrayerReminderPlan({
    required PrayerLocationPreferences prefs,
    required List<PrayerTimeSetting> settings,
    required DateTime nowLocal,
    int daysAhead = _maxDaysAhead,
    Duration? utcOffset,
  }) {
    final enabled = settings.where((s) => s.reminderEnabled).toList();
    if (enabled.isEmpty) return const <PlannedPrayerReminder>[];

    final byPrayer = {for (final s in enabled) s.prayerName: s};
    final plan = <PlannedPrayerReminder>[];

    for (int day = 0; day < daysAhead; day++) {
      final date = DateTime(nowLocal.year, nowLocal.month, nowLocal.day + day);
      final resolved = PrayerTimeCalculator.resolveAll(
        localDate: date,
        prefs: prefs,
        settings: settings,
        utcOffset: utcOffset,
      );

      for (final prayer in PrayerName.values) {
        final setting = byPrayer[prayer];
        if (setting == null) continue;
        final prayerDt = resolved[prayer]?.localDateTime;
        if (prayerDt == null) continue;

        final triggerAt =
            prayerDt.subtract(Duration(minutes: setting.reminderOffsetMinutes));
        if (!triggerAt.isAfter(nowLocal)) continue;

        plan.add(
          PlannedPrayerReminder(
            id: _baseReminderId + day * 10 + prayer.index,
            prayerName: prayer,
            prayerTime: prayerDt,
            triggerAt: triggerAt,
            offsetMinutes: setting.reminderOffsetMinutes,
          ),
        );
      }
    }

    return plan;
  }

  Future<bool> initialize() async {
    if (kIsWeb) return false;
    if (_initialized) return true;

    if (!_tzInitialized) {
      tz_data.initializeTimeZones();
      _tzInitialized = true;
    }

    const settings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      linux: LinuxInitializationSettings(defaultActionName: 'Open LifeOS'),
    );

    try {
      final result = await _plugin.initialize(settings: settings);
      _initialized = result ?? false;
      return _initialized;
    } catch (_) {
      return false;
    }
  }

  /// Cancels old prayer reminders and schedules upcoming ones on Android.
  /// Returns an honest user-facing status string on every platform.
  Future<String> schedulePrayerReminders({
    required PrayerLocationPreferences prefs,
    required List<PrayerTimeSetting> settings,
    required DateTime nowLocal,
  }) async {
    if (!supportsScheduling) {
      return platformSupportNotice;
    }

    final ready = await initialize();
    if (!ready) {
      return 'Could not initialize Android notifications. Preferences are saved locally.';
    }

    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    if (android != null) {
      final granted = await android.requestNotificationsPermission();
      if (granted == false) {
        return 'Notification permission denied. Enable notifications in Android settings to receive prayer reminders.';
      }
    }

    // Clear previously scheduled prayer reminder IDs cleanly.
    await _cancelPrayerIds();

    final plan = buildPrayerReminderPlan(
      prefs: prefs,
      settings: settings,
      nowLocal: nowLocal,
    );
    if (plan.isEmpty) {
      final hasEnabled = settings.any((s) => s.reminderEnabled);
      return hasEnabled
          ? 'No upcoming prayer times to schedule. Set your location or manual times.'
          : 'No prayer reminders enabled.';
    }

    var scheduleMode = AndroidScheduleMode.inexactAllowWhileIdle;
    if (android != null) {
      final canExact = await android.canScheduleExactNotifications() ?? false;
      if (canExact) {
        scheduleMode = AndroidScheduleMode.exactAllowWhileIdle;
      } else {
        final grantedExact = await android.requestExactAlarmsPermission() ?? false;
        if (grantedExact) {
          scheduleMode = AndroidScheduleMode.exactAllowWhileIdle;
        }
      }
    }

    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        _channelId,
        _channelName,
        channelDescription: 'Opt-in notifications at scheduled prayer times.',
        importance: Importance.high,
        priority: Priority.high,
      ),
    );

    var scheduledCount = 0;
    for (final item in plan) {
      final triggerUtc = tz.TZDateTime.from(item.triggerAt.toUtc(), tz.UTC);
      final body = item.offsetMinutes == 0
          ? 'It is time for ${item.prayerName.label}.'
          : '${item.prayerName.label} is in ${item.offsetMinutes} minutes (${PrayerTimeCalculator.formatHm(item.prayerTime)}).';
      try {
        await _plugin.zonedSchedule(
          id: item.id,
          title: item.prayerName.label,
          body: body,
          scheduledDate: triggerUtc,
          notificationDetails: details,
          androidScheduleMode: scheduleMode,
        );
        scheduledCount++;
      } catch (_) {
        // Continue scheduling remaining reminders.
      }
    }

    if (scheduledCount == 0) {
      return 'Failed to schedule prayer reminders on this device.';
    }
    return 'Scheduled $scheduledCount upcoming prayer reminders (${scheduleMode == AndroidScheduleMode.exactAllowWhileIdle ? 'exact' : 'inexact'}).';
  }

  Future<String> syncPrayerReminderPreferences(
    List<PrayerTimeSetting> settings, {
    PrayerLocationPreferences prefs = const PrayerLocationPreferences(),
    DateTime? nowLocal,
  }) {
    return schedulePrayerReminders(
      prefs: prefs,
      settings: settings,
      nowLocal: nowLocal ?? DateTime.now(),
    );
  }

  Future<void> _cancelPrayerIds() async {
    for (int day = 0; day < _maxDaysAhead; day++) {
      for (int p = 0; p < PrayerName.values.length; p++) {
        try {
          await _plugin.cancel(id: _baseReminderId + day * 10 + p);
        } catch (_) {}
      }
    }
  }

  Future<void> cancelAll() async {
    if (kIsWeb) return;
    try {
      await _plugin.cancelAll();
    } catch (_) {
      // Safe no-op when notifications are unavailable.
    }
  }
}

final notificationServiceProvider = Provider<NotificationService>((ref) {
  return NotificationService();
});
