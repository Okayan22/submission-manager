import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as timezone_data;
import 'package:timezone/timezone.dart' as timezone;

import '../models/assignment.dart';

/// Schedules the three reminders on the current device.
///
/// The operating system is responsible for delivering scheduled notifications
/// while the app is closed. The app does not need a background timer.
class NotificationService {
  NotificationService();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  static const _offsets = <Duration>[
    Duration(hours: 24),
    Duration(hours: 5),
    Duration(hours: 1),
  ];
  static const _labels = <String>['1日', '5時間', '1時間'];

  Future<void> initialize() async {
    timezone_data.initializeTimeZones();
    try {
      final localZone = await FlutterTimezone.getLocalTimezone();
      timezone.setLocalLocation(timezone.getLocation(localZone.identifier));
    } catch (_) {
      // TZDateTime still preserves the correct instant if the device cannot
      // provide its IANA time-zone name. The normal device path sets it above.
    }

    const settings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      iOS: DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      ),
      macOS: DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      ),
      windows: WindowsInitializationSettings(
        appName: 'Due',
        appUserModelId: 'dev.noko.noko',
        guid: 'b6caa15d-a0f1-4fe4-90dc-2b7b094f7650',
      ),
    );
    if (kIsWeb) return;
    await _plugin.initialize(settings: settings);
  }

  Future<bool> requestPermission() async {
    if (kIsWeb) {
      return await _plugin
              .resolvePlatformSpecificImplementation<
                WebFlutterLocalNotificationsPlugin
              >()
              ?.requestNotificationsPermission() ??
          false;
    }

    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return await _plugin
                .resolvePlatformSpecificImplementation<
                  AndroidFlutterLocalNotificationsPlugin
                >()
                ?.requestNotificationsPermission() ??
            false;
      case TargetPlatform.iOS:
        return await _plugin
                .resolvePlatformSpecificImplementation<
                  IOSFlutterLocalNotificationsPlugin
                >()
                ?.requestPermissions(alert: true, badge: true, sound: true) ??
            false;
      case TargetPlatform.macOS:
        return await _plugin
                .resolvePlatformSpecificImplementation<
                  MacOSFlutterLocalNotificationsPlugin
                >()
                ?.requestPermissions(alert: true, badge: true, sound: true) ??
            false;
      case TargetPlatform.windows:
        // Windows permissions are controlled in Windows notification settings.
        return true;
      default:
        return false;
    }
  }

  /// Returns null when the current platform does not expose notification
  /// permission status through this plugin.
  Future<bool?> areNotificationsEnabled() async {
    if (kIsWeb) {
      try {
        final webPlugin = _plugin
            .resolvePlatformSpecificImplementation<
              WebFlutterLocalNotificationsPlugin
            >();
        return webPlugin?.permissionStatus == WebNotificationPermission.granted;
      } catch (_) {
        return null;
      }
    }

    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return await _plugin
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >()
            ?.areNotificationsEnabled();
      case TargetPlatform.iOS:
        return (await _plugin
                .resolvePlatformSpecificImplementation<
                  IOSFlutterLocalNotificationsPlugin
                >()
                ?.checkPermissions())
            ?.isEnabled;
      case TargetPlatform.macOS:
        return (await _plugin
                .resolvePlatformSpecificImplementation<
                  MacOSFlutterLocalNotificationsPlugin
                >()
                ?.checkPermissions())
            ?.isEnabled;
      default:
        return null;
    }
  }

  /// Opens the app-specific notification settings on supported platforms.
  Future<bool> openNotificationSettings() async {
    if (kIsWeb) return false;

    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return await _plugin
                .resolvePlatformSpecificImplementation<
                  AndroidFlutterLocalNotificationsPlugin
                >()
                ?.openAppNotificationSettings() ??
            false;
      case TargetPlatform.iOS:
        return await _plugin
                .resolvePlatformSpecificImplementation<
                  IOSFlutterLocalNotificationsPlugin
                >()
                ?.openAppNotificationSettings() ??
            false;
      case TargetPlatform.macOS:
        return await _plugin
                .resolvePlatformSpecificImplementation<
                  MacOSFlutterLocalNotificationsPlugin
                >()
                ?.openAppNotificationSettings() ??
            false;
      default:
        return false;
    }
  }

  Future<void> scheduleAll(Iterable<Assignment> assignments) async {
    // Browser notifications cannot be scheduled for a future time by this
    // plugin. Keep deadline reminders available in native builds only.
    if (kIsWeb) return;
    await _plugin.cancelAll();
    final now = DateTime.now();
    final pending = <_PendingReminder>[];
    for (final assignment in assignments) {
      if (assignment.deleted || assignment.completed) continue;
      for (var index = 0; index < _offsets.length; index++) {
        final triggerAt = assignment.dueAt.subtract(_offsets[index]);
        if (triggerAt.isAfter(now)) {
          pending.add(_PendingReminder(assignment, index, triggerAt));
        }
      }
    }
    pending.sort((a, b) => a.triggerAt.compareTo(b.triggerAt));

    // iOS keeps at most 64 pending local notifications. Leave a little room
    // below that limit so iOS can reserve notifications for other features.
    final reminderLimit = defaultTargetPlatform == TargetPlatform.iOS
        ? 60
        : pending.length;
    for (final reminder in pending.take(reminderLimit)) {
      final assignment = reminder.assignment;
      final index = reminder.index;
      await _plugin.zonedSchedule(
        id: _notificationId(assignment.id, index),
        title: '提出まであと${_labels[index]}',
        body: '${assignment.title} · ${_formatDueDate(assignment.dueAt)}',
        scheduledDate: timezone.TZDateTime.from(
          reminder.triggerAt,
          timezone.local,
        ),
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            'assignment_reminders',
            '提出物リマインダー',
            channelDescription: '提出期限の前に通知します',
            importance: Importance.high,
            priority: Priority.high,
          ),
          iOS: DarwinNotificationDetails(),
          macOS: DarwinNotificationDetails(),
          windows: WindowsNotificationDetails(),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        payload: assignment.id,
      );
    }
  }

  Future<void> cancel(String assignmentId) async {
    for (var index = 0; index < _offsets.length; index++) {
      await _plugin.cancel(id: _notificationId(assignmentId, index));
    }
  }

  Future<void> cancelAll() => _plugin.cancelAll();

  int _notificationId(String id, int index) {
    // Stable FNV-1a hash: the same assignment keeps the same OS notification
    // identifiers after an app restart.
    var hash = 0x811c9dc5;
    for (final rune in id.runes) {
      hash = ((hash ^ rune) * 0x01000193) & 0x7fffffff;
    }
    return ((hash * 4) + index) & 0x7fffffff;
  }

  String _formatDueDate(DateTime date) {
    final weekday = const ['月', '火', '水', '木', '金', '土', '日'][date.weekday - 1];
    final hour = date.hour.toString().padLeft(2, '0');
    final minute = date.minute.toString().padLeft(2, '0');
    return '${date.month}月${date.day}日($weekday) $hour:$minute';
  }
}

class _PendingReminder {
  const _PendingReminder(this.assignment, this.index, this.triggerAt);

  final Assignment assignment;
  final int index;
  final DateTime triggerAt;
}
