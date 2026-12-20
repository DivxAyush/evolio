import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../shared/models/daily_model.dart';
import '../../shared/models/task_model.dart';

/// Syncs today's remaining tasks to the native Android Home Screen Widget.
/// No-op on non-Android platforms or if the platform channel is unavailable.
class HomeWidgetService {
  HomeWidgetService._();

  static const MethodChannel _channel =
      MethodChannel('com.trivon.evolio/widget');

  static bool get _isAndroid => !kIsWeb && Platform.isAndroid;

  static Future<void> syncDailyTasks(DailyViewModel view) async {
    if (!_isAndroid || view.localDate.isEmpty) return;

    final remaining = view.tasks.where((t) => !t.isCompleted).toList()
      ..sort((a, b) {
        final at = a.reminderEnabled ? (a.reminderTime ?? '99:99') : '99:99';
        final bt = b.reminderEnabled ? (b.reminderTime ?? '99:99') : '99:99';
        final cmp = at.compareTo(bt);
        if (cmp != 0) return cmp;
        return a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });

    final payload = jsonEncode({
      'loggedIn': true,
      'localDate': view.localDate,
      'totalCount': view.progress.totalTasks,
      'completedCount': view.progress.completedTasks,
      'remainingCount': remaining.length,
      'completionPercentage': view.progress.completionPercentage,
      'tasks': remaining
          .take(20)
          .map(
            (t) => {
              'id': t.taskId,
              'name': t.name,
              'category': t.category == TaskCategory.food ? 'FOOD' : 'DAILY_HABIT',
              'reminderTime':
                  t.reminderEnabled ? (t.reminderTime ?? '') : '',
            },
          )
          .toList(),
    });

    try {
      await _channel.invokeMethod<bool>('updateTasksWidget', {
        'payload': payload,
      });
    } catch (_) {
      // Widget channel unavailable (e.g. unit tests / unsupported host).
    }
  }

  static Future<void> clear() async {
    if (!_isAndroid) return;
    try {
      await _channel.invokeMethod<bool>('clearTasksWidget');
    } catch (_) {}
  }
}
