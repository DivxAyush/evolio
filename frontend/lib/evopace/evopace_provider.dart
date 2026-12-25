import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../shared/providers/auth_provider.dart';
import '../shared/providers/core_providers.dart';
import '../shared/providers/daily_provider.dart';
import 'evopace_model.dart';
import 'evopace_native_service.dart';

final stridioNativeServiceProvider = Provider<StridioNativeService>((ref) {
  return StridioNativeService();
});

final runCalendarMonthProvider = StateProvider<DateTime>((ref) {
  final now = DateTime.now();
  return DateTime(now.year, now.month, 1);
});

class ActiveRunNotifier extends Notifier<ActiveRunSnapshot> {
  StreamSubscription<ActiveRunSnapshot>? _sub;

  @override
  ActiveRunSnapshot build() {
    final native = ref.read(stridioNativeServiceProvider);
    _sub?.cancel();
    _sub = native.snapshotStream.listen((snap) {
      state = snap;
    });
    ref.onDispose(() {
      _sub?.cancel();
    });
    unawaited(hydrateFromNative());
    return const ActiveRunSnapshot();
  }

  Future<void> hydrateFromNative() async {
    final snap =
        await ref.read(stridioNativeServiceProvider).getActiveSnapshot();
    if (snap != null && snap.isActive) {
      state = snap;
    } else if (state.isActive) {
      state = const ActiveRunSnapshot();
    }
  }

  Future<StridioPermissionStatus> checkPermissions() {
    return ref.read(stridioNativeServiceProvider).checkPermissions();
  }

  Future<StridioPermissionStatus> requestPermissions() {
    return ref.read(stridioNativeServiceProvider).requestPermissions();
  }

  Future<void> startRun() async {
    final user = ref.read(userProvider);
    final weightKg = user?.weightKg ?? 68.0;
    final clientRunId =
        'run_${DateTime.now().millisecondsSinceEpoch}_${(user?.id ?? 'u').hashCode}';
    await ref.read(stridioNativeServiceProvider).startRun(
          weightKg: weightKg,
          clientRunId: clientRunId,
        );
    await hydrateFromNative();
  }

  Future<void> pauseRun() async {
    await ref.read(stridioNativeServiceProvider).pauseRun();
  }

  Future<void> resumeRun() async {
    await ref.read(stridioNativeServiceProvider).resumeRun();
  }

  Future<void> discardRun() async {
    await ref.read(stridioNativeServiceProvider).discardRun();
    state = const ActiveRunSnapshot();
  }

  Future<RunModel?> finishAndSaveRun({String? customTitle}) async {
    final snap = await ref.read(stridioNativeServiceProvider).stopRun();
    final effective = snap ?? state;
    state = const ActiveRunSnapshot();

    if (effective.distanceMeters < 15 && effective.movingSeconds < 5) {
      return null;
    }

    final startedAt = effective.startedAtMs > 0
        ? DateTime.fromMillisecondsSinceEpoch(effective.startedAtMs)
        : DateTime.now().subtract(Duration(seconds: effective.durationSeconds));
    final endedAt = DateTime.now();
    final localDate =
        '${startedAt.year.toString().padLeft(4, '0')}-${startedAt.month.toString().padLeft(2, '0')}-${startedAt.day.toString().padLeft(2, '0')}';

    final title = (customTitle != null && customTitle.trim().isNotEmpty)
        ? customTitle.trim()
        : _defaultTitle(startedAt.hour);

    final run = RunModel(
      id: effective.clientRunId,
      clientRunId: effective.clientRunId,
      title: title,
      localDate: localDate,
      startedAt: startedAt,
      endedAt: endedAt,
      durationSeconds:
          effective.durationSeconds < 1 ? 1 : effective.durationSeconds,
      movingSeconds: effective.movingSeconds < 1 ? 1 : effective.movingSeconds,
      distanceMeters:
          effective.distanceMeters < 10 ? 10 : effective.distanceMeters,
      avgPaceSecondsPerKm: effective.avgPaceSecondsPerKm,
      bestPaceSecondsPerKm: effective.bestPaceSecondsPerKm,
      caloriesBurned: effective.caloriesBurned,
      ignoredVehicleSeconds: effective.ignoredVehicleSeconds,
      splits: effective.splits,
      routePoints: effective.routePoints,
      isPendingSync: true,
    );

    return ref.read(runRepositoryProvider).saveCompletedRun(run);
  }

  String _defaultTitle(int hour) {
    if (hour < 11) return 'Morning Run';
    if (hour < 16) return 'Afternoon Run';
    if (hour < 20) return 'Evening Run';
    return 'Night Run';
  }
}

final activeRunProvider =
    NotifierProvider<ActiveRunNotifier, ActiveRunSnapshot>(
        ActiveRunNotifier.new);

final runRepositoryProvider = Provider<RunRepository>((ref) {
  return RunRepository(ref);
});

class RunRepository {
  RunRepository(this._ref);
  final Ref _ref;

  static const _pendingKey = 'stridio_pending_runs';
  final Set<String> _inFlightClientRunIds = <String>{};

  List<RunModel> getPendingRuns(String userId) {
    final raw = _ref
        .read(localPreferencesServiceProvider)
        .getCachedScopedList(userId, _pendingKey);
    if (raw == null) return const [];
    return raw
        .whereType<Map<String, dynamic>>()
        .map(RunModel.fromJson)
        .toList();
  }

  Future<void> _setPendingRuns(String userId, List<RunModel> runs) async {
    await _ref.read(localPreferencesServiceProvider).cacheScopedList(
          userId,
          _pendingKey,
          runs.map((r) => r.toCacheJson()).toList(),
        );
  }

  /// Saves immediately to local pending storage so the Run Completed / Flex sheet
  /// opens instantly with zero network wait, then uploads in the background.
  Future<RunModel> saveCompletedRun(RunModel run) async {
    final userId = _ref.read(userProvider)?.id;
    if (userId != null) {
      final pending = [...getPendingRuns(userId)];
      pending.removeWhere((r) => r.clientRunId == run.clientRunId);
      pending.insert(0, run);
      await _setPendingRuns(userId, pending);
      _ref.invalidate(runDayRunsProvider(run.localDate));
      _ref.read(runSummaryProvider.notifier).applyLocalPendingRun(run);
      _ref.read(runCalendarProvider.notifier).applyLocalPendingRun(run);
      unawaited(_syncRunInBackground(userId, run));
    }
    return run;
  }

  Future<void> _syncRunInBackground(String userId, RunModel run) async {
    if (_inFlightClientRunIds.contains(run.clientRunId)) return;
    _inFlightClientRunIds.add(run.clientRunId);
    try {
      await _ref
          .read(dioClientProvider)
          .post('/runs', data: run.toApiPayload());
      final pending = [...getPendingRuns(userId)];
      pending.removeWhere((r) => r.clientRunId == run.clientRunId);
      await _setPendingRuns(userId, pending);
      _ref.invalidate(runDayRunsProvider(run.localDate));
      await refreshAllRunViews();
    } catch (_) {
      // Offline or transient network error — remains safely queued locally.
    } finally {
      _inFlightClientRunIds.remove(run.clientRunId);
    }
  }

  Future<void> syncPendingRuns() async {
    final auth = _ref.read(authProvider);
    final userId = auth.user?.id;
    if (auth.status != AuthStatus.authenticated || userId == null) return;

    final pending = getPendingRuns(userId);
    if (pending.isEmpty) return;

    bool syncedAny = false;
    for (final run in pending) {
      if (_inFlightClientRunIds.contains(run.clientRunId)) continue;
      _inFlightClientRunIds.add(run.clientRunId);
      try {
        await _ref
            .read(dioClientProvider)
            .post('/runs', data: run.toApiPayload());
        final latestPending = [...getPendingRuns(userId)];
        latestPending.removeWhere((r) => r.clientRunId == run.clientRunId);
        await _setPendingRuns(userId, latestPending);
        _ref.invalidate(runDayRunsProvider(run.localDate));
        syncedAny = true;
      } catch (_) {
        // Keep in pending queue for next sync attempt.
      } finally {
        _inFlightClientRunIds.remove(run.clientRunId);
      }
    }
    if (syncedAny) {
      await refreshAllRunViews();
    }
  }

  Future<void> deleteRun(RunModel run) async {
    final userId = _ref.read(userProvider)?.id;
    if (userId != null) {
      final pending = [...getPendingRuns(userId)];
      final hadPending = pending.any((r) => r.clientRunId == run.clientRunId);
      if (hadPending) {
        pending.removeWhere((r) => r.clientRunId == run.clientRunId);
        await _setPendingRuns(userId, pending);
      }
      if (!run.isPendingSync || (run.id.isNotEmpty && run.id != run.clientRunId)) {
        await _ref.read(dioClientProvider).delete('/runs/${run.id}');
      }
    } else {
      await _ref.read(dioClientProvider).delete('/runs/${run.id}');
    }
    _ref.invalidate(runDayRunsProvider(run.localDate));
    await refreshAllRunViews();
  }

  Future<void> refreshAllRunViews() async {
    await Future.wait([
      _ref.read(runSummaryProvider.notifier).silentRefresh(),
      _ref.read(runCalendarProvider.notifier).silentRefresh(),
      _ref.read(todayTasksProvider.notifier).silentRefresh(),
    ]);
  }
}

class RunSummaryNotifier extends AsyncNotifier<RunSummaryModel> {
  static const _cacheKey = 'runs_summary';

  @override
  Future<RunSummaryModel> build() async {
    final auth = ref.watch(authProvider);
    if (auth.status != AuthStatus.authenticated) return RunSummaryModel.empty;

    final userId = auth.user?.id;
    if (userId != null) {
      final cached = ref
          .read(localPreferencesServiceProvider)
          .getCachedScopedJson(userId, _cacheKey);
      if (cached != null) {
        unawaited(silentRefresh());
        return _mergePendingIntoSummary(
          userId,
          RunSummaryModel.fromJson(cached['summary'] is Map<String, dynamic>
              ? cached['summary'] as Map<String, dynamic>
              : cached),
        );
      }
    }

    return _fetch(userId);
  }

  RunSummaryModel _mergePendingIntoSummary(
    String? userId,
    RunSummaryModel remote,
  ) {
    if (userId == null) return remote;
    final pending = ref.read(runRepositoryProvider).getPendingRuns(userId);
    if (pending.isEmpty) return remote;

    final now = DateTime.now();
    final todayIso =
        '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    final monthPrefix = todayIso.substring(0, 7);

    int todayDist = remote.todayDistanceMeters;
    int todayMoving = remote.todayMovingSeconds;
    int todayCount = remote.todayRunsCount;
    int monthDist = remote.monthDistanceMeters;
    int monthMoving = remote.monthMovingSeconds;
    int monthCount = remote.monthRunsCount;

    for (final p in pending) {
      if (p.localDate == todayIso) {
        todayDist += p.distanceMeters;
        todayMoving += p.movingSeconds;
        todayCount += 1;
      }
      if (p.localDate.startsWith(monthPrefix)) {
        monthDist += p.distanceMeters;
        monthMoving += p.movingSeconds;
        monthCount += 1;
      }
    }

    final sortedPending = [...pending]
      ..sort((a, b) => b.startedAt.compareTo(a.startedAt));
    final newestPending = sortedPending.first;
    final latestRun = (remote.latestRun == null ||
            newestPending.startedAt.isAfter(remote.latestRun!.startedAt))
        ? newestPending
        : remote.latestRun;

    return RunSummaryModel(
      hasData: true,
      todayDistanceMeters: todayDist,
      todayMovingSeconds: todayMoving,
      todayRunsCount: todayCount,
      monthDistanceMeters: monthDist,
      monthMovingSeconds: monthMoving,
      monthRunsCount: monthCount,
      latestRun: latestRun,
    );
  }

  void applyLocalPendingRun(RunModel run) {
    final current = state.valueOrNull ?? RunSummaryModel.empty;
    final now = DateTime.now();
    final todayIso =
        '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    final monthPrefix = todayIso.substring(0, 7);
    final isToday = run.localDate == todayIso;
    final isThisMonth = run.localDate.startsWith(monthPrefix);
    final latest = current.latestRun;
    final currentTodayIsFresh = latest == null || latest.localDate == todayIso;
    final baseTodayDist = currentTodayIsFresh ? current.todayDistanceMeters : 0;
    final baseTodayMov = currentTodayIsFresh ? current.todayMovingSeconds : 0;
    final baseTodayCount = currentTodayIsFresh ? current.todayRunsCount : 0;
    final currentMonthIsFresh =
        latest == null || latest.localDate.startsWith(monthPrefix);
    final baseMonthDist = currentMonthIsFresh ? current.monthDistanceMeters : 0;
    final baseMonthMov = currentMonthIsFresh ? current.monthMovingSeconds : 0;
    final baseMonthCount = currentMonthIsFresh ? current.monthRunsCount : 0;

    state = AsyncValue.data(
      RunSummaryModel(
        hasData: true,
        todayDistanceMeters: baseTodayDist + (isToday ? run.distanceMeters : 0),
        todayMovingSeconds: baseTodayMov + (isToday ? run.movingSeconds : 0),
        todayRunsCount: baseTodayCount + (isToday ? 1 : 0),
        monthDistanceMeters:
            baseMonthDist + (isThisMonth ? run.distanceMeters : 0),
        monthMovingSeconds:
            baseMonthMov + (isThisMonth ? run.movingSeconds : 0),
        monthRunsCount: baseMonthCount + (isThisMonth ? 1 : 0),
        latestRun: run,
      ),
    );
  }

  Future<RunSummaryModel> _fetch(String? userId) async {
    try {
      final data = await ref.read(dioClientProvider).get('/runs/summary');
      if (userId != null) {
        await ref
            .read(localPreferencesServiceProvider)
            .cacheScopedJson(userId, _cacheKey, data);
      }
      final rawSummary = data['summary'] as Map<String, dynamic>?;
      final remote = rawSummary != null
          ? RunSummaryModel.fromJson(rawSummary)
          : RunSummaryModel.empty;
      return _mergePendingIntoSummary(userId, remote);
    } catch (_) {
      return _mergePendingIntoSummary(userId, RunSummaryModel.empty);
    }
  }

  Future<void> silentRefresh() async {
    final auth = ref.read(authProvider);
    if (auth.status != AuthStatus.authenticated) return;
    try {
      final fresh = await _fetch(auth.user?.id);
      state = AsyncValue.data(fresh);
    } catch (_) {}
  }

  Future<void> refresh() async {
    await ref.read(runRepositoryProvider).syncPendingRuns();
    await silentRefresh();
  }
}

final runSummaryProvider =
    AsyncNotifierProvider<RunSummaryNotifier, RunSummaryModel>(
        RunSummaryNotifier.new);

class RunCalendarNotifier extends AsyncNotifier<RunCalendarModel> {
  @override
  Future<RunCalendarModel> build() async {
    final auth = ref.watch(authProvider);
    final monthDt = ref.watch(runCalendarMonthProvider);
    if (auth.status != AuthStatus.authenticated) {
      return RunCalendarModel(
        year: monthDt.year,
        month: monthDt.month,
        todayLocalDate: '',
        monthTotals: const RunCalendarMonthTotals(),
        days: const [],
      );
    }

    final userId = auth.user?.id;
    final key = 'runs_cal_${monthDt.year}_${monthDt.month}';
    if (userId != null) {
      final cached = ref
          .read(localPreferencesServiceProvider)
          .getCachedScopedJson(userId, key);
      if (cached != null) {
        unawaited(silentRefresh());
        return _mergePending(userId, RunCalendarModel.fromJson(cached));
      }
    }

    return _fetch(userId, monthDt);
  }

  RunCalendarModel _mergePending(String? userId, RunCalendarModel remote) {
    if (userId == null) return remote;
    final prefix =
        '${remote.year.toString().padLeft(4, '0')}-${remote.month.toString().padLeft(2, '0')}';
    final pending = ref
        .read(runRepositoryProvider)
        .getPendingRuns(userId)
        .where((r) => r.localDate.startsWith(prefix))
        .toList();
    if (pending.isEmpty) return remote;

    final byDate = <String, List<RunModel>>{};
    for (final r in pending) {
      byDate.putIfAbsent(r.localDate, () => []).add(r);
    }

    int extraDist = 0;
    int extraMoving = 0;
    int extraCal = 0;
    for (final p in pending) {
      extraDist += p.distanceMeters;
      extraMoving += p.movingSeconds;
      extraCal += p.caloriesBurned;
    }

    final updatedDays = remote.days.map((d) {
      final list = byDate[d.localDate];
      if (list == null || list.isEmpty) return d;
      final dist = d.distanceMeters +
          list.fold<int>(0, (s, e) => s + e.distanceMeters);
      final mov =
          d.movingSeconds + list.fold<int>(0, (s, e) => s + e.movingSeconds);
      final cal = d.caloriesBurned +
          list.fold<int>(0, (s, e) => s + e.caloriesBurned);
      final km = dist / 1000.0;
      return RunCalendarDay(
        localDate: d.localDate,
        isToday: d.isToday,
        isFuture: d.isFuture,
        hasRun: true,
        runsCount: d.runsCount + list.length,
        distanceMeters: dist,
        movingSeconds: mov,
        caloriesBurned: cal,
        avgPaceSecondsPerKm: km > 0.01 ? (mov / km).round() : 0,
      );
    }).toList();

    final totalDist = remote.monthTotals.distanceMeters + extraDist;
    final totalMov = remote.monthTotals.movingSeconds + extraMoving;
    final km = totalDist / 1000.0;

    return RunCalendarModel(
      year: remote.year,
      month: remote.month,
      todayLocalDate: remote.todayLocalDate,
      monthTotals: RunCalendarMonthTotals(
        runsCount: remote.monthTotals.runsCount + pending.length,
        distanceMeters: totalDist,
        movingSeconds: totalMov,
        caloriesBurned: remote.monthTotals.caloriesBurned + extraCal,
        avgPaceSecondsPerKm: km > 0.01 ? (totalMov / km).round() : 0,
      ),
      days: updatedDays,
    );
  }

  void applyLocalPendingRun(RunModel run) {
    final current = state.valueOrNull;
    if (current == null) return;
    final prefix =
        '${current.year.toString().padLeft(4, '0')}-${current.month.toString().padLeft(2, '0')}';
    if (!run.localDate.startsWith(prefix)) return;

    final updatedDays = current.days.map((d) {
      if (d.localDate != run.localDate) return d;
      final dist = d.distanceMeters + run.distanceMeters;
      final mov = d.movingSeconds + run.movingSeconds;
      final km = dist / 1000.0;
      return RunCalendarDay(
        localDate: d.localDate,
        isToday: d.isToday,
        isFuture: d.isFuture,
        hasRun: true,
        runsCount: d.runsCount + 1,
        distanceMeters: dist,
        movingSeconds: mov,
        caloriesBurned: d.caloriesBurned + run.caloriesBurned,
        avgPaceSecondsPerKm: km > 0.01 ? (mov / km).round() : 0,
      );
    }).toList();

    final totalDist = current.monthTotals.distanceMeters + run.distanceMeters;
    final totalMov = current.monthTotals.movingSeconds + run.movingSeconds;
    final km = totalDist / 1000.0;

    state = AsyncValue.data(
      RunCalendarModel(
        year: current.year,
        month: current.month,
        todayLocalDate: current.todayLocalDate,
        monthTotals: RunCalendarMonthTotals(
          runsCount: current.monthTotals.runsCount + 1,
          distanceMeters: totalDist,
          movingSeconds: totalMov,
          caloriesBurned: current.monthTotals.caloriesBurned + run.caloriesBurned,
          avgPaceSecondsPerKm: km > 0.01 ? (totalMov / km).round() : 0,
        ),
        days: updatedDays,
      ),
    );
  }

  Future<RunCalendarModel> _fetch(String? userId, DateTime monthDt) async {
    final key = 'runs_cal_${monthDt.year}_${monthDt.month}';
    try {
      final data = await ref.read(dioClientProvider).get(
        '/runs/calendar',
        queryParameters: {'year': monthDt.year, 'month': monthDt.month},
      );
      if (userId != null) {
        await ref
            .read(localPreferencesServiceProvider)
            .cacheScopedJson(userId, key, data);
      }
      return _mergePending(userId, RunCalendarModel.fromJson(data));
    } catch (_) {
      final daysInMonth = DateTime(monthDt.year, monthDt.month + 1, 0).day;
      final now = DateTime.now();
      final todayIso =
          '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
      final fallbackDays = List.generate(daysInMonth, (i) {
        final d =
            '${monthDt.year.toString().padLeft(4, '0')}-${monthDt.month.toString().padLeft(2, '0')}-${(i + 1).toString().padLeft(2, '0')}';
        return RunCalendarDay(
          localDate: d,
          isToday: d == todayIso,
          isFuture: d.compareTo(todayIso) > 0,
          hasRun: false,
          runsCount: 0,
          distanceMeters: 0,
          movingSeconds: 0,
          caloriesBurned: 0,
          avgPaceSecondsPerKm: 0,
        );
      });
      return _mergePending(
        userId,
        RunCalendarModel(
          year: monthDt.year,
          month: monthDt.month,
          todayLocalDate: todayIso,
          monthTotals: const RunCalendarMonthTotals(),
          days: fallbackDays,
        ),
      );
    }
  }

  Future<void> silentRefresh() async {
    final auth = ref.read(authProvider);
    if (auth.status != AuthStatus.authenticated) return;
    final monthDt = ref.read(runCalendarMonthProvider);
    try {
      final fresh = await _fetch(auth.user?.id, monthDt);
      state = AsyncValue.data(fresh);
    } catch (_) {}
  }

  Future<void> refresh() async {
    await silentRefresh();
  }
}

final runCalendarProvider =
    AsyncNotifierProvider<RunCalendarNotifier, RunCalendarModel>(
        RunCalendarNotifier.new);

final runDayRunsProvider =
    FutureProvider.family<List<RunModel>, String>((ref, date) async {
  final userId = ref.read(userProvider)?.id;
  final pending = userId != null
      ? ref
          .read(runRepositoryProvider)
          .getPendingRuns(userId)
          .where((r) => r.localDate == date)
          .toList()
      : <RunModel>[];

  try {
    final data = await ref.read(dioClientProvider).get(
      '/runs',
      queryParameters: {'date': date},
    );
    final raw = (data['runs'] as List?) ?? [];
    final remote =
        raw.whereType<Map<String, dynamic>>().map(RunModel.fromJson).toList();
    final seenIds = remote.map((r) => r.clientRunId).toSet();
    final uniquePending =
        pending.where((p) => !seenIds.contains(p.clientRunId)).toList();
    return [...uniquePending, ...remote];
  } catch (_) {
    return pending;
  }
});
