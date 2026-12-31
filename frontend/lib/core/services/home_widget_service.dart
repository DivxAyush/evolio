import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../shared/models/daily_model.dart';
import '../../shared/models/task_model.dart';

/// Syncs today's tasks, streak, nutrition & EvoPace telemetry to the native
/// Android Home Screen Widgets suite.
class HomeWidgetService {
  HomeWidgetService._();

  static const MethodChannel _channel =
      MethodChannel('com.trivon.evolio/widget');

  static bool get _isAndroid => !kIsWeb && Platform.isAndroid;

  static int _computeStreakDays(DailyViewModel view) {
    final strip = view.weeklyStrip;
    if (strip.isEmpty) {
      return (view.progress.totalTasks > 0 &&
              view.progress.remainingTasks == 0)
          ? 1
          : 0;
    }
    var streak = 0;
    final nonFuture = strip.where((d) => !d.isFuture).toList();
    for (var i = nonFuture.length - 1; i >= 0; i--) {
      final d = nonFuture[i];
      final todayDone = d.isToday &&
          view.progress.totalTasks > 0 &&
          view.progress.remainingTasks == 0;
      if (d.status == 'ACHIEVED' || todayDone) {
        streak++;
      } else if (d.isToday) {
        // Today still in progress doesn't break yesterday's streak yet.
        continue;
      } else {
        break;
      }
    }
    return streak;
  }

  static List<Map<String, dynamic>> _buildFiveDayStrip(DailyViewModel view) {
    final nonFuture = view.weeklyStrip.where((d) => !d.isFuture).toList();
    final slice = nonFuture.length > 5
        ? nonFuture.sublist(nonFuture.length - 5)
        : nonFuture;
    return slice.map((d) {
      final done = d.status == 'ACHIEVED' ||
          (d.isToday &&
              view.progress.totalTasks > 0 &&
              view.progress.remainingTasks == 0);
      final letter =
          d.weekdayShort.isNotEmpty ? d.weekdayShort[0].toUpperCase() : 'D';
      return {
        'label': letter,
        'done': done,
        'isToday': d.isToday,
      };
    }).toList();
  }

  static Future<void> syncDailyTasks(DailyViewModel view) async {
    if (!_isAndroid || view.localDate.isEmpty) return;
    final payload = buildPayloadJson(view);

    try {
      await _channel.invokeMethod<bool>('updateTasksWidget', {
        'payload': payload,
      });
    } catch (_) {
      // Widget channel unavailable (e.g. unit tests / unsupported host).
    }
  }

  @visibleForTesting
  static String buildPayloadJson(DailyViewModel view) {
    final remaining = view.tasks.where((t) => !t.isCompleted).toList()
      ..sort((a, b) {
        final at = a.reminderEnabled ? (a.reminderTime ?? '99:99') : '99:99';
        final bt = b.reminderEnabled ? (b.reminderTime ?? '99:99') : '99:99';
        final cmp = at.compareTo(bt);
        if (cmp != 0) return cmp;
        return a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });

    return jsonEncode({
      'loggedIn': true,
      'localDate': view.localDate,
      'totalCount': view.progress.totalTasks,
      'completedCount': view.progress.completedTasks,
      'remainingCount': remaining.length,
      'completionPercentage': view.progress.completionPercentage,
      'streakDays': _computeStreakDays(view),
      'weekDays': _buildFiveDayStrip(view),
      'calories': view.nutritionSummary.calories,
      'targetCalories': view.nutritionSummary.targetCalories,
      'proteinGrams': view.nutritionSummary.proteinGrams.round(),
      'targetProteinGrams': view.nutritionSummary.targetProteinGrams,
      'todaySteps': view.runSummary.todaySteps,
      'todayDistanceMeters': view.runSummary.todayDistanceMeters,
      'tasks': remaining
          .take(20)
          .map(
            (t) => {
              'id': t.taskId,
              'name': t.name,
              'category':
                  t.category == TaskCategory.food ? 'FOOD' : 'DAILY_HABIT',
              'reminderTime':
                  t.reminderEnabled ? (t.reminderTime ?? '') : '',
            },
          )
          .toList(),
    });
  }

  static Future<void> clear() async {
    if (!_isAndroid) return;
    try {
      await _channel.invokeMethod<bool>('clearTasksWidget');
    } catch (_) {}
  }
}
