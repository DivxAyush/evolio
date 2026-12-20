import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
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
  Map<String, dynamic>? _pendingColdStartPayload;
  Future<void> _reconcileChain = Future.value();

  static const String _taskChannelId = 'evolio_task_reminders_v2';
  static const String _taskChannelName = 'Task Reminders';
  static const String _taskChannelDesc =
      'Scheduled reminders for your daily food and habit tasks.';
  static const String _dailyChannelId = 'evolio_daily_summary_v2';
  static const String _dailyChannelName = 'Daily Completion Reminder';
  static const String _dailyChannelDesc =
      'Compact check-in reminder when today still has incomplete tasks.';

  static const int _rollingWindowDays = 14;
  static const int _maxScheduledAlarms = 180;
  static const Color _accentColor = Color(0xFFC6F135);

  Future<void> initialize({NotificationTapCallback? onTap}) async {
    if (onTap != null) {
      _onTap = onTap;
      if (_pendingColdStartPayload != null) {
        final pending = _pendingColdStartPayload!;
        _pendingColdStartPayload = null;
        _onTap?.call(pending);
      }
    }
    if (_initialized) return;

    tz_data.initializeTimeZones();
    try {
      var tzName = await FlutterTimezone.getLocalTimezone();
      if (tzName == 'Asia/Calcutta') {
        tzName = 'Asia/Kolkata';
      }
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
          if (_onTap != null) {
            _onTap!.call(parsed);
          } else {
            _pendingColdStartPayload = parsed;
          }
        } catch (_) {}
      },
    );

    // Capture notification tap that cold-launched the terminated app.
    try {
      final launchDetails = await _plugin.getNotificationAppLaunchDetails();
      final payload = launchDetails?.notificationResponse?.payload;
      if ((launchDetails?.didNotificationLaunchApp ?? false) &&
          payload != null &&
          payload.isNotEmpty) {
        final parsed = jsonDecode(payload) as Map<String, dynamic>;
        if (_onTap != null) {
          _onTap!.call(parsed);
        } else {
          _pendingColdStartPayload = parsed;
        }
      }
    } catch (_) {}

    if (!kIsWeb && Platform.isAndroid) {
      final androidImpl = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      await androidImpl?.createNotificationChannel(
        const AndroidNotificationChannel(
          _taskChannelId,
          _taskChannelName,
          description: _taskChannelDesc,
          importance: Importance.max,
          playSound: true,
          enableVibration: true,
          enableLights: true,
          ledColor: _accentColor,
        ),
      );
      await androidImpl?.createNotificationChannel(
        const AndroidNotificationChannel(
          _dailyChannelId,
          _dailyChannelName,
          description: _dailyChannelDesc,
          importance: Importance.high,
          playSound: true,
          enableVibration: true,
          enableLights: true,
          ledColor: _accentColor,
        ),
      );
    }

    _initialized = true;
  }

  Map<String, dynamic>? consumeInitialTapPayload() {
    final p = _pendingColdStartPayload;
    _pendingColdStartPayload = null;
    return p;
  }

  Future<void> showInstantTestNotification({
    required bool privateMode,
    required bool playSound,
    required bool enableVibration,
  }) async {
    await initialize();
    await _plugin.show(
      999001,
      privateMode ? 'Evolio Reminder' : 'Evolio notifications active',
      privateMode
          ? 'Tap to open your daily checklist.'
          : 'Reminders are working. Tap to view today\'s tasks.',
      NotificationDetails(
        android: _buildDailyDetails(
          privateMode: privateMode,
          playSound: playSound,
          enableVibration: enableVibration,
        ),
        iOS: DarwinNotificationDetails(
          presentAlert: true,
          presentSound: playSound,
        ),
      ),
      payload: jsonEncode({'type': 'DAILY_SUMMARY', 'isTest': true}),
    );
  }

  Future<bool> requestPermissions() async {
    if (kIsWeb) return false;
    await initialize();
    if (Platform.isAndroid) {
      final androidImpl = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      final granted = await androidImpl?.requestNotificationsPermission();
      final exactAllowed = await canScheduleExactAlarms();
      if (!exactAllowed) {
        await androidImpl?.requestExactAlarmsPermission();
      }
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
    await initialize();
    if (Platform.isAndroid) {
      final androidImpl = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      return (await androidImpl?.areNotificationsEnabled()) ?? false;
    }
    return true;
  }

  Future<bool> canScheduleExactAlarms() async {
    if (kIsWeb || !Platform.isAndroid) return true;
    await initialize();
    final androidImpl = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    return (await androidImpl?.canScheduleExactNotifications()) ?? true;
  }

  Future<AndroidScheduleMode> _resolveScheduleMode() async {
    final exact = await canScheduleExactAlarms();
    return exact
        ? AndroidScheduleMode.exactAllowWhileIdle
        : AndroidScheduleMode.inexactAllowWhileIdle;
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
    await initialize();
    await _plugin.cancelAll();
  }

  Future<void> cancelTaskOccurrence({
    required String taskId,
    required String localDate,
  }) async {
    await initialize();
    await _plugin.cancel(stableNotificationId('task:$taskId:$localDate'));
  }

  Future<void> cancelTaskAcrossWindow({
    required String taskId,
    required String startDate,
    required String endDate,
  }) async {
    await initialize();
    final start = _parseDateOnly(startDate);
    final end = _parseDateOnly(endDate);
    if (start == null || end == null) return;
    var cursor = start;
    while (!cursor.isAfter(end)) {
      final dateStr = _isoDate(cursor);
      await _plugin.cancel(stableNotificationId('task:$taskId:$dateStr'));
      cursor = cursor.add(const Duration(days: 1));
    }
  }

  AndroidNotificationDetails _buildTaskDetails({
    required bool privateMode,
    required bool playSound,
    required bool enableVibration,
  }) {
    return AndroidNotificationDetails(
      _taskChannelId,
      _taskChannelName,
      channelDescription: _taskChannelDesc,
      importance: Importance.max,
      priority: Priority.high,
      color: _accentColor,
      subText: 'Task Reminder',
      category: AndroidNotificationCategory.reminder,
      visibility: privateMode
          ? NotificationVisibility.private
          : NotificationVisibility.public,
      styleInformation: const DefaultStyleInformation(true, true),
      playSound: playSound,
      enableVibration: enableVibration,
      autoCancel: true,
    );
  }

  AndroidNotificationDetails _buildDailyDetails({
    required bool privateMode,
    required bool playSound,
    required bool enableVibration,
  }) {
    return AndroidNotificationDetails(
      _dailyChannelId,
      _dailyChannelName,
      channelDescription: _dailyChannelDesc,
      importance: Importance.high,
      priority: Priority.high,
      color: _accentColor,
      subText: 'Daily Check-in',
      category: AndroidNotificationCategory.reminder,
      visibility: privateMode
          ? NotificationVisibility.private
          : NotificationVisibility.public,
      styleInformation: const DefaultStyleInformation(true, true),
      playSound: playSound,
      enableVibration: enableVibration,
      autoCancel: true,
    );
  }

  Future<void> _safeZonedSchedule({
    required int id,
    required String title,
    required String body,
    required tz.TZDateTime scheduled,
    required NotificationDetails details,
    required AndroidScheduleMode mode,
    required String payload,
  }) async {
    try {
      await _plugin.zonedSchedule(
        id,
        title,
        body,
        scheduled,
        details,
        androidScheduleMode: mode,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
        payload: payload,
      );
    } catch (_) {
      if (mode == AndroidScheduleMode.exactAllowWhileIdle) {
        try {
          await _plugin.zonedSchedule(
            id,
            title,
            body,
            scheduled,
            details,
            androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
            uiLocalNotificationDateInterpretation:
                UILocalNotificationDateInterpretation.absoluteTime,
            payload: payload,
          );
        } catch (_) {}
      }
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
    AndroidScheduleMode? scheduleMode,
  }) async {
    await initialize();
    final parts = hhmm.split(':');
    if (parts.length != 2) return;
    final hour = int.tryParse(parts[0]) ?? 9;
    final minute = int.tryParse(parts[1]) ?? 0;

    final parsedDate = _parseDateOnly(localDate);
    if (parsedDate == null) return;
    final scheduled = tz.TZDateTime(
      tz.local,
      parsedDate.year,
      parsedDate.month,
      parsedDate.day,
      hour,
      minute,
    );

    if (!scheduled.isAfter(tz.TZDateTime.now(tz.local))) return;

    final displayTime = _formatDisplayTime(hour, minute);
    final title = privateMode ? 'Evolio Reminder' : taskName;
    final body = privateMode
        ? 'Scheduled item · $displayTime'
        : '$displayTime · Tap to mark complete';

    final mode = scheduleMode ?? await _resolveScheduleMode();

    await _safeZonedSchedule(
      id: stableNotificationId('task:$taskId:$localDate'),
      title: title,
      body: body,
      scheduled: scheduled,
      details: NotificationDetails(
        android: _buildTaskDetails(
          privateMode: privateMode,
          playSound: playSound,
          enableVibration: enableVibration,
        ),
        iOS: DarwinNotificationDetails(
          presentAlert: true,
          presentSound: playSound,
        ),
      ),
      mode: mode,
      payload: jsonEncode({
        'type': 'TASK',
        'taskId': taskId,
        'planId': planId,
        'localDate': localDate,
      }),
    );
  }

  Future<void> updateTodayDailyReminder({
    required bool notificationsEnabled,
    required bool dailyReminderEnabled,
    required String dailyReminderTime,
    required bool privateMode,
    required bool playSound,
    required bool enableVibration,
    required List<String> remainingTaskNames,
  }) async {
    await initialize();
    final now = tz.TZDateTime.now(tz.local);
    final today = DateTime(now.year, now.month, now.day);
    final dateStr = _isoDate(today);
    final id = stableNotificationId('daily:$dateStr');

    await _plugin.cancel(id);

    if (!notificationsEnabled ||
        !dailyReminderEnabled ||
        remainingTaskNames.isEmpty) {
      return;
    }

    final parts = dailyReminderTime.split(':');
    final hour = parts.length == 2 ? (int.tryParse(parts[0]) ?? 22) : 22;
    final minute = parts.length == 2 ? (int.tryParse(parts[1]) ?? 0) : 0;

    final scheduled = tz.TZDateTime(
      tz.local,
      today.year,
      today.month,
      today.day,
      hour,
      minute,
    );
    if (!scheduled.isAfter(now)) return;

    final count = remainingTaskNames.length;
    final preview = remainingTaskNames.take(3).join(', ');
    final suffix = count > 3 ? ' +${count - 3} more' : '';

    final mode = await _resolveScheduleMode();
    await _safeZonedSchedule(
      id: id,
      title: privateMode
          ? 'Evolio'
          : '$count ${count == 1 ? 'task' : 'tasks'} left today',
      body: privateMode
          ? 'Check in on your remaining tasks.'
          : 'Incomplete: $preview$suffix',
      scheduled: scheduled,
      details: NotificationDetails(
        android: _buildDailyDetails(
          privateMode: privateMode,
          playSound: playSound,
          enableVibration: enableVibration,
        ),
        iOS: DarwinNotificationDetails(
          presentAlert: true,
          presentSound: playSound,
        ),
      ),
      mode: mode,
      payload: jsonEncode({'type': 'DAILY_SUMMARY', 'localDate': dateStr}),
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
    List<String> remainingTaskNames = const [],
  }) {
    // Serialize reconciliations so concurrent calls never cancel each other.
    _reconcileChain = _reconcileChain.then((_) async {
      await _performReconcile(
        notificationsEnabled: notificationsEnabled,
        taskRemindersEnabled: taskRemindersEnabled,
        dailyReminderEnabled: dailyReminderEnabled,
        dailyReminderTime: dailyReminderTime,
        privateMode: privateMode,
        playSound: playSound,
        enableVibration: enableVibration,
        tasks: tasks,
        remainingTaskNames: remainingTaskNames,
      );
    }).catchError((_) {});
    return _reconcileChain;
  }

  Future<void> _performReconcile({
    required bool notificationsEnabled,
    required bool taskRemindersEnabled,
    required bool dailyReminderEnabled,
    required String dailyReminderTime,
    required bool privateMode,
    required bool playSound,
    required bool enableVibration,
    required List<ScheduledTaskReminderInput> tasks,
    required List<String> remainingTaskNames,
  }) async {
    await initialize();
    await _plugin.cancelAll();
    if (!notificationsEnabled) return;

    final mode = await _resolveScheduleMode();
    final now = tz.TZDateTime.now(tz.local);
    final today = DateTime(now.year, now.month, now.day);
    final windowEnd = today.add(const Duration(days: _rollingWindowDays));
    var scheduledCount = 0;

    if (taskRemindersEnabled) {
      for (final item in tasks) {
        if (!item.reminderEnabled || item.reminderTime == null) continue;
        final planStart = _parseDateOnly(item.effectiveFromDate);
        final planEnd = _parseDateOnly(item.effectiveToDate);
        final startCursor = planStart != null && planStart.isAfter(today)
            ? planStart
            : today;
        final limit = planEnd != null && planEnd.isBefore(windowEnd)
            ? planEnd
            : windowEnd;

        var cursor = startCursor;
        while (!cursor.isAfter(limit) &&
            scheduledCount < _maxScheduledAlarms) {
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
              scheduleMode: mode,
            );
            scheduledCount++;
          }
          cursor = cursor.add(const Duration(days: 1));
        }
      }
    }

    if (dailyReminderEnabled) {
      await updateTodayDailyReminder(
        notificationsEnabled: notificationsEnabled,
        dailyReminderEnabled: dailyReminderEnabled,
        dailyReminderTime: dailyReminderTime,
        privateMode: privateMode,
        playSound: playSound,
        enableVibration: enableVibration,
        remainingTaskNames: remainingTaskNames,
      );

      // Schedule upcoming days when user has tasks defined
      if (tasks.isNotEmpty) {
        final parts = dailyReminderTime.split(':');
        final hour = parts.length == 2 ? (int.tryParse(parts[0]) ?? 22) : 22;
        final minute = parts.length == 2 ? (int.tryParse(parts[1]) ?? 0) : 0;

        for (var i = 1; i <= 7 && scheduledCount < _maxScheduledAlarms; i++) {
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
          if (!scheduled.isAfter(now)) continue;

          await _safeZonedSchedule(
            id: stableNotificationId('daily:$dateStr'),
            title: privateMode ? 'Evolio' : 'Incomplete tasks check-in',
            body: privateMode
                ? 'Check in on your daily tasks.'
                : 'Review any remaining tasks before day ends.',
            scheduled: scheduled,
            details: NotificationDetails(
              android: _buildDailyDetails(
                privateMode: privateMode,
                playSound: playSound,
                enableVibration: enableVibration,
              ),
              iOS: DarwinNotificationDetails(
                presentAlert: true,
                presentSound: playSound,
              ),
            ),
            mode: mode,
            payload: jsonEncode({'type': 'DAILY_SUMMARY', 'localDate': dateStr}),
          );
          scheduledCount++;
        }
      }
    }
  }

  DateTime? _parseDateOnly(String raw) {
    final trimmed = raw.trim();
    if (trimmed.length >= 10) {
      final datePart = trimmed.substring(0, 10);
      final parts = datePart.split('-');
      if (parts.length == 3) {
        final y = int.tryParse(parts[0]);
        final m = int.tryParse(parts[1]);
        final d = int.tryParse(parts[2]);
        if (y != null && m != null && d != null) {
          return DateTime(y, m, d);
        }
      }
    }
    return DateTime.tryParse(trimmed);
  }

  String _formatDisplayTime(int hour, int minute) {
    final period = hour >= 12 ? 'PM' : 'AM';
    final h12 = hour % 12 == 0 ? 12 : hour % 12;
    final mStr = minute.toString().padLeft(2, '0');
    return '$h12:$mStr $period';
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
