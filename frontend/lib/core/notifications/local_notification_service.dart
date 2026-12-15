import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

typedef NotificationTapCallback = void Function(Map<String, dynamic> payload);

class LocalNotificationService {
  LocalNotificationService();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  bool _initialized = false;
  NotificationTapCallback? _onTap;

  static const String _taskChannelId = 'evolio_task_reminders';
  static const String _taskChannelName = 'Task Reminders';
  static const String _dailyChannelId = 'evolio_daily_summary';
  static const String _dailyChannelName = 'Daily Completion Reminder';

  static const int _rollingWindowDays = 21;

  Future<void> initialize({NotificationTapCallback? onTap}) async {
    _onTap = onTap;
    if (_initialized) return;

    tz_data.initializeTimeZones();
    try {
      final tzName = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(tzName));
    } catch (_) {
      tz.setLocalLocation(tz.getLocation('Asia/Kolkata'));
    }

    const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
    const iosSettings = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );

    await _plugin.initialize(
      const InitializationSettings(android: androidSettings, iOS: iosSettings),
      onDidReceiveNotificationResponse: (response) {
        if (response.payload == null || response.payload!.isEmpty) return;
        try {
          final parsed = jsonDecode(response.payload!) as Map<String, dynamic>;
          _onTap?.call(parsed);
        } catch (_) {}
      },
    );

    _initialized = true;
  }

  Future<bool> requestPermissions() async {
    if (kIsWeb) return false;
    if (Platform.isAndroid) {
      final androidImpl = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      final granted = await androidImpl?.requestNotificationsPermission();
      return granted ?? false;
    }
    if (Platform.isIOS) {
      final iosImpl = _plugin.resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin>();
      final granted = await iosImpl?.requestPermissions(
        alert: true,
        badge: true,
        sound: true,
      );
      return granted ?? false;
    }
    return false;
  }

  Future<bool> arePermissionsEnabled() async {
    if (kIsWeb) return false;
    if (Platform.isAndroid) {
      final androidImpl = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      return (await androidImpl?.areNotificationsEnabled()) ?? false;
    }
    return true;
  }

  int stableNotificationId(String key) {
    var hash = 0x811c9dc5;
    for (var i = 0; i < key.length; i++) {
      hash ^= key.codeUnitAt(i);
      hash = (hash * 0x01000193) & 0x7fffffff;
    }
    return hash == 0 ? 1 : hash;
  }

  Future<void> cancelAll() async {
    if (!_initialized) return;
    await _plugin.cancelAll();
  }

  Future<void> cancelTaskOccurrence({
    required String taskId,
    required String localDate,
  }) async {
    if (!_initialized) return;
    await _plugin.cancel(stableNotificationId('task:$taskId:$localDate'));
  }

  Future<void> cancelTaskAcrossWindow({
    required String taskId,
    required String startDate,
    required String endDate,
  }) async {
    if (!_initialized) return;
    final start = DateTime.parse(startDate);
    final end = DateTime.parse(endDate);
    var cursor = start;
    while (!cursor.isAfter(end)) {
      final dateStr = _isoDate(cursor);
      await _plugin.cancel(stableNotificationId('task:$taskId:$dateStr'));
      cursor = cursor.add(const Duration(days: 1));
    }
  }

  Future<void> scheduleTaskOccurrence({
    required String taskId,
    required String planId,
    required String taskName,
    required String localDate,
    required String hhmm,
    required bool privateMode,
    required bool playSound,
    required bool enableVibration,
  }) async {
    if (!_initialized) return;
    final parts = hhmm.split(':');
    if (parts.length != 2) return;
    final hour = int.tryParse(parts[0]) ?? 9;
    final minute = int.tryParse(parts[1]) ?? 0;

    final parsedDate = DateTime.parse(localDate);
    final scheduled = tz.TZDateTime(
      tz.local,
      parsedDate.year,
      parsedDate.month,
      parsedDate.day,
      hour,
      minute,
    );

    if (!scheduled.isAfter(tz.TZDateTime.now(tz.local))) return;

    final title = privateMode ? 'Evolio Reminder' : taskName;
    final body = privateMode
        ? 'You have a scheduled item in your active plan.'
        : "It's time to complete your planned task.";

    await _plugin.zonedSchedule(
      stableNotificationId('task:$taskId:$localDate'),
      title,
      body,
      scheduled,
      NotificationDetails(
        android: AndroidNotificationDetails(
          _taskChannelId,
          _taskChannelName,
          importance: Importance.high,
          priority: Priority.high,
          playSound: playSound,
          enableVibration: enableVibration,
        ),
        iOS: DarwinNotificationDetails(
          presentAlert: true,
          presentSound: playSound,
        ),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
      payload: jsonEncode({
        'type': 'TASK',
        'taskId': taskId,
        'planId': planId,
        'localDate': localDate,
      }),
    );
  }

  Future<void> reconcileSchedules({
    required bool notificationsEnabled,
    required bool taskRemindersEnabled,
    required bool dailyReminderEnabled,
    required String dailyReminderTime,
    required bool privateMode,
    required bool playSound,
    required bool enableVibration,
    required List<ScheduledTaskReminderInput> tasks,
  }) async {
    if (!_initialized) return;
    await _plugin.cancelAll();
    if (!notificationsEnabled) return;

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final windowEnd = today.add(const Duration(days: _rollingWindowDays));

    if (taskRemindersEnabled) {
      for (final item in tasks) {
        if (!item.reminderEnabled || item.reminderTime == null) continue;
        final planStart = DateTime.parse(item.effectiveFromDate);
        final planEnd = DateTime.parse(item.effectiveToDate);

        var cursor = planStart.isAfter(today) ? planStart : today;
        final limit = planEnd.isBefore(windowEnd) ? planEnd : windowEnd;

        while (!cursor.isAfter(limit)) {
          final dateStr = _isoDate(cursor);
          final isTodayCompleted =
              item.completedToday && dateStr == _isoDate(today);
          if (!isTodayCompleted) {
            await scheduleTaskOccurrence(
              taskId: item.taskId,
              planId: item.planId,
              taskName: item.taskName,
              localDate: dateStr,
              hhmm: item.reminderTime!,
              privateMode: privateMode,
              playSound: playSound,
              enableVibration: enableVibration,
            );
          }
          cursor = cursor.add(const Duration(days: 1));
        }
      }
    }

    if (dailyReminderEnabled) {
      final parts = dailyReminderTime.split(':');
      final hour = parts.length == 2 ? (int.tryParse(parts[0]) ?? 22) : 22;
      final minute = parts.length == 2 ? (int.tryParse(parts[1]) ?? 0) : 0;

      for (var i = 0; i <= 7; i++) {
        final target = today.add(Duration(days: i));
        final dateStr = _isoDate(target);
        final scheduled = tz.TZDateTime(
          tz.local,
          target.year,
          target.month,
          target.day,
          hour,
          minute,
        );
        if (!scheduled.isAfter(tz.TZDateTime.now(tz.local))) continue;

        await _plugin.zonedSchedule(
          stableNotificationId('daily:$dateStr'),
          privateMode ? 'Evolio' : 'Make today count.',
          privateMode
              ? 'Check in on your daily plan.'
              : 'Review your remaining tasks before the day ends.',
          scheduled,
          NotificationDetails(
            android: AndroidNotificationDetails(
              _dailyChannelId,
              _dailyChannelName,
              importance: Importance.defaultImportance,
              priority: Priority.defaultPriority,
              playSound: playSound,
              enableVibration: enableVibration,
            ),
            iOS: DarwinNotificationDetails(
              presentAlert: true,
              presentSound: playSound,
            ),
          ),
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          uiLocalNotificationDateInterpretation:
              UILocalNotificationDateInterpretation.absoluteTime,
          payload: jsonEncode({'type': 'DAILY_SUMMARY'}),
        );
      }
    }
  }

  String _isoDate(DateTime dt) {
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }
}

class ScheduledTaskReminderInput {
  const ScheduledTaskReminderInput({
    required this.taskId,
    required this.planId,
    required this.taskName,
    required this.effectiveFromDate,
    required this.effectiveToDate,
    required this.reminderEnabled,
    required this.reminderTime,
    required this.completedToday,
  });

  final String taskId;
  final String planId;
  final String taskName;
  final String effectiveFromDate;
  final String effectiveToDate;
  final bool reminderEnabled;
  final String? reminderTime;
  final bool completedToday;
}
