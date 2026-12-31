import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/prayer/domain/prayer_models.dart';

/// Platform-aware notification service for gentle, strictly opt-in reminders.
///
/// LifeOS avoids noisy or guilt-based notifications. On platforms without
/// persistent background scheduling support (such as Web or certain desktop
/// configurations), calls return an honest status message instead of failing.
class NotificationService {
  NotificationService([FlutterLocalNotificationsPlugin? plugin])
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;
  bool _initialized = false;

  Future<bool> initialize() async {
    if (kIsWeb) return false;
    if (_initialized) return true;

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

  Future<String> syncPrayerReminderPreferences(
    List<PrayerTimeSetting> settings,
  ) async {
    final enabled = settings.where((s) => s.reminderEnabled).toList();
    if (kIsWeb) {
      return 'Reminder preferences are saved locally. Browser background '
          'notifications are not active on Web.';
    }

    final ready = await initialize();
    if (!ready) {
      return 'Reminder preferences are saved locally, but OS notifications '
          'could not be initialized on this platform.';
    }

    if (enabled.isEmpty) {
      await _plugin.cancelAll();
      return 'No reminders enabled. Cleared any scheduled LifeOS reminders.';
    }

    final names = enabled
        .map((s) => '${s.prayerName.label} (${s.scheduledTime})')
        .join(', ');

    try {
      await _plugin.show(
        id: 100,
        title: 'LifeOS prayer reminders updated',
        body: 'Saved gentle reminder preferences for: $names.',
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            'lifeos_gentle_reminders',
            'Gentle reminders',
            channelDescription: 'Optional calm reminders configured in LifeOS.',
            importance: Importance.defaultImportance,
            priority: Priority.defaultPriority,
          ),
          linux: LinuxNotificationDetails(),
        ),
      );
      return 'Notification service ready. Active preferences: $names.';
    } catch (_) {
      return 'Saved preferences locally ($names). OS notification delivery '
          'is unavailable in this environment.';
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
