import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

enum LaunchTargetType { task, dailySummary, route }

class LaunchTarget {
  const LaunchTarget._({
    required this.type,
    this.taskId,
    this.planId,
    this.localDate,
    this.completed,
    this.route,
  });

  factory LaunchTarget.task({
    required String taskId,
    String? planId,
    String? localDate,
    bool? completed,
  }) {
    return LaunchTarget._(
      type: LaunchTargetType.task,
      taskId: taskId,
      planId: planId,
      localDate: localDate,
      completed: completed,
    );
  }

  const LaunchTarget.dailySummary()
      : this._(type: LaunchTargetType.dailySummary);

  factory LaunchTarget.route(String route) {
    return LaunchTarget._(type: LaunchTargetType.route, route: route);
  }

  final LaunchTargetType type;
  final String? taskId;
  final String? planId;
  final String? localDate;
  final bool? completed;
  final String? route;

  static LaunchTarget? fromNotificationPayload(Map<String, dynamic> payload) {
    final type = payload['type'] as String?;
    if (type == 'TASK') {
      final taskId = payload['taskId'] as String?;
      if (taskId == null || taskId.isEmpty) return null;
      return LaunchTarget.task(
        taskId: taskId,
        planId: payload['planId'] as String?,
        localDate: payload['localDate'] as String?,
      );
    }
    if (type == 'DAILY_SUMMARY') {
      return const LaunchTarget.dailySummary();
    }
    if (type == 'ROUTE') {
      final route = payload['route'] as String?;
      if (route == null || route.isEmpty) return null;
      return LaunchTarget.route(route);
    }
    return null;
  }

  static LaunchTarget? fromNativeMap(Map<dynamic, dynamic>? raw) {
    if (raw == null) return null;
    final openRoute = raw['openRoute'] as String?;
    if (openRoute != null && openRoute.isNotEmpty) {
      return LaunchTarget.route(openRoute);
    }
    final widgetTaskId = raw['widgetTaskId'] as String?;
    if (widgetTaskId != null && widgetTaskId.isNotEmpty) {
      return LaunchTarget.task(taskId: widgetTaskId);
    }
    return null;
  }

  String buildRoutePath() {
    switch (type) {
      case LaunchTargetType.dailySummary:
        return '/home';
      case LaunchTargetType.route:
        return route ?? '/home';
      case LaunchTargetType.task:
        final params = <String, String>{};
        if (planId != null && planId!.isNotEmpty) params['planId'] = planId!;
        if (localDate != null && localDate!.isNotEmpty) {
          params['date'] = localDate!;
        }
        if (completed != null) params['completed'] = completed.toString();
        return Uri(
          path: '/tasks/$taskId',
          queryParameters: params.isEmpty ? null : params,
        ).toString();
    }
  }
}

class LaunchNavigationService {
  static const MethodChannel _channel =
      MethodChannel('com.trivon.evolio/navigation');

  static bool get _isAndroid => !kIsWeb && Platform.isAndroid;

  LaunchTarget? _pending;
  bool _listenerRegistered = false;

  bool get hasPending => _pending != null;

  void setPending(LaunchTarget? target) {
    if (target != null) {
      _pending = target;
    }
  }

  LaunchTarget? consumePending() {
    final t = _pending;
    _pending = null;
    return t;
  }

  Future<void> initializeNativeListener(
    void Function(LaunchTarget target) onTarget,
  ) async {
    if (!_isAndroid) return;

    if (!_listenerRegistered) {
      _listenerRegistered = true;
      _channel.setMethodCallHandler((call) async {
        if (call.method == 'onLaunchTarget') {
          final raw = call.arguments as Map<dynamic, dynamic>?;
          final target = LaunchTarget.fromNativeMap(raw);
          if (target != null) {
            onTarget(target);
          }
        }
      });
    }

    try {
      final initial = await _channel
          .invokeMethod<Map<dynamic, dynamic>>('getInitialLaunchTarget');
      final target = LaunchTarget.fromNativeMap(initial);
      if (target != null) {
        onTarget(target);
      }
    } catch (_) {}
  }
}

/// Routes the user directly to the notification or widget target while keeping
/// `/home` cleanly underneath pushed routes so Back returns into the app.
void navigateToLaunchTarget(GoRouter router, LaunchTarget target) {
  final currentUri = router.routerDelegate.currentConfiguration.uri.toString();
  final currentLoc = router.routerDelegate.currentConfiguration.uri.path;
  final fromSplashOrAuth = currentLoc == '/splash' ||
      currentLoc == '/login' ||
      currentLoc == '/register' ||
      currentLoc == '/onboarding';

  const shellRoutes = {'/home', '/tasks', '/nutrition', '/profile'};
  final dest = target.buildRoutePath();

  if (target.type == LaunchTargetType.dailySummary ||
      shellRoutes.contains(dest)) {
    if (currentLoc != dest) {
      router.go(dest);
    }
    return;
  }

  if (currentUri == dest) return;

  if (fromSplashOrAuth) {
    router.go('/home');
  }
  router.push(dest);
}
