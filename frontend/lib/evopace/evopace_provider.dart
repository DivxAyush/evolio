import 'dart:async';
import 'dart:math' as math;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../shared/providers/auth_provider.dart';
import '../shared/providers/core_providers.dart';
import '../shared/providers/daily_provider.dart';
import 'evopace_groups_provider.dart';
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

  Future<bool> startRun({
    EvoPaceActivityType activityType = EvoPaceActivityType.run,
  }) async {
    final user = ref.read(userProvider);
    final weightKg = user?.weightKg ?? 68.0;
    final prefix = activityType == EvoPaceActivityType.walk ? 'walk' : 'run';
    final clientRunId =
        '${prefix}_${DateTime.now().millisecondsSinceEpoch}_${(user?.id ?? 'u').hashCode}';
    final started = await ref.read(stridioNativeServiceProvider).startRun(
          weightKg: weightKg,
          clientRunId: clientRunId,
          activityType: activityType.apiValue,
        );
    await hydrateFromNative();
    return started;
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
        : StridioFormat.defaultSessionTitle(
            effective.activityType.apiValue,
            startedAt,
          );

    final run = RunModel(
      id: effective.clientRunId,
      clientRunId: effective.clientRunId,
      title: title,
      activityType: effective.activityType,
      steps: effective.steps,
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
      elevationGainMeters: effective.elevationGainMeters,
      maxElevationMeters: effective.maxElevationMeters,
      ignoredVehicleSeconds: effective.ignoredVehicleSeconds,
      splits: effective.splits,
      routePoints: effective.routePoints,
      isPendingSync: true,
    );

    return ref.read(runRepositoryProvider).saveCompletedRun(run);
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
  Future<void>? _syncFuture;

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
      _ref.invalidate(evoPaceDashboardProvider);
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

  Future<void> syncPendingRuns() {
    if (_syncFuture != null) return _syncFuture!;
    _syncFuture = _performSyncPendingRuns().whenComplete(() {
      _syncFuture = null;
    });
    return _syncFuture!;
  }

  Future<void> _performSyncPendingRuns() async {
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
    _ref.invalidate(evoPaceDashboardProvider);
    await Future.wait([
      _ref.read(runSummaryProvider.notifier).silentRefresh(),
      _ref.read(runCalendarProvider.notifier).silentRefresh(),
      _ref.read(todayTasksProvider.notifier).silentRefresh(),
      _ref.read(evoGroupsProvider.notifier).silentRefresh(),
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
    final cachedSteps =
        await ref.read(stridioNativeServiceProvider).getCachedTodaySteps();
    if (userId != null) {
      final cached = ref
          .read(localPreferencesServiceProvider)
          .getCachedScopedJson(userId, _cacheKey);
      if (cached != null) {
        unawaited(silentRefresh());
        final summary = RunSummaryModel.fromJson(
          cached['summary'] is Map<String, dynamic>
              ? cached['summary'] as Map<String, dynamic>
              : cached,
        );
        return _mergePendingIntoSummary(
          userId,
          summary,
          cachedTodaySteps: cachedSteps,
          cachedLocalDate: cached['_cachedLocalDate'] as String?,
        );
      }
    }

    return _fetch(userId);
  }

  RunSummaryModel _mergePendingIntoSummary(
    String? userId,
    RunSummaryModel remote, {
    int cachedTodaySteps = 0,
    String? cachedLocalDate,
  }) {
    final now = DateTime.now();
    final todayIso =
        '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    final monthPrefix = todayIso.substring(0, 7);

    final sameDay = cachedLocalDate == null
        ? (remote.latestRun == null || remote.latestRun!.localDate == todayIso)
        : cachedLocalDate == todayIso;
    final sameMonth = cachedLocalDate == null
        ? (remote.latestRun == null ||
            remote.latestRun!.localDate.startsWith(monthPrefix))
        : cachedLocalDate.startsWith(monthPrefix);

    int todayDist = sameDay ? remote.todayDistanceMeters : 0;
    int todayMoving = sameDay ? remote.todayMovingSeconds : 0;
    int todayCount = sameDay ? remote.todayRunsCount : 0;
    int todaySteps = math.max(sameDay ? remote.todaySteps : 0, cachedTodaySteps);
    int monthDist = sameMonth ? remote.monthDistanceMeters : 0;
    int monthMoving = sameMonth ? remote.monthMovingSeconds : 0;
    int monthCount = sameMonth ? remote.monthRunsCount : 0;
    int monthSteps = math.max(
      sameMonth ? remote.monthSteps : 0,
      cachedTodaySteps,
    );

    final pending = userId != null
        ? ref.read(runRepositoryProvider).getPendingRuns(userId)
        : const <RunModel>[];
    if (pending.isEmpty) {
      return RunSummaryModel(
        hasData: remote.hasData,
        todayDistanceMeters: todayDist,
        todayMovingSeconds: todayMoving,
        todayRunsCount: todayCount,
        todaySteps: todaySteps,
        monthDistanceMeters: monthDist,
        monthMovingSeconds: monthMoving,
        monthRunsCount: monthCount,
        monthSteps: monthSteps,
        latestRun: remote.latestRun,
      );
    }

    for (final p in pending) {
      if (p.localDate == todayIso) {
        todayDist += p.distanceMeters;
        todayMoving += p.movingSeconds;
        todayCount += 1;
        todaySteps += p.steps;
      }
      if (p.localDate.startsWith(monthPrefix)) {
        monthDist += p.distanceMeters;
        monthMoving += p.movingSeconds;
        monthCount += 1;
        monthSteps += p.steps;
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
      todaySteps: todaySteps,
      monthDistanceMeters: monthDist,
      monthMovingSeconds: monthMoving,
      monthRunsCount: monthCount,
      monthSteps: monthSteps,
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
    final baseTodaySteps = currentTodayIsFresh ? current.todaySteps : 0;
    final currentMonthIsFresh =
        latest == null || latest.localDate.startsWith(monthPrefix);
    final baseMonthDist = currentMonthIsFresh ? current.monthDistanceMeters : 0;
    final baseMonthMov = currentMonthIsFresh ? current.monthMovingSeconds : 0;
    final baseMonthCount = currentMonthIsFresh ? current.monthRunsCount : 0;
    final baseMonthSteps = currentMonthIsFresh ? current.monthSteps : 0;

    state = AsyncValue.data(
      RunSummaryModel(
        hasData: true,
        todayDistanceMeters: baseTodayDist + (isToday ? run.distanceMeters : 0),
        todayMovingSeconds: baseTodayMov + (isToday ? run.movingSeconds : 0),
        todayRunsCount: baseTodayCount + (isToday ? 1 : 0),
        todaySteps: baseTodaySteps + (isToday ? run.steps : 0),
        monthDistanceMeters:
            baseMonthDist + (isThisMonth ? run.distanceMeters : 0),
        monthMovingSeconds:
            baseMonthMov + (isThisMonth ? run.movingSeconds : 0),
        monthRunsCount: baseMonthCount + (isThisMonth ? 1 : 0),
        monthSteps: baseMonthSteps + (isThisMonth ? run.steps : 0),
        latestRun: run,
      ),
    );
  }

  void updateTodayStepsLocal(int cachedTodaySteps) {
    final cur = state.valueOrNull;
    if (cur == null || cachedTodaySteps <= cur.todaySteps) return;
    final delta = cachedTodaySteps - cur.todaySteps;
    state = AsyncValue.data(
      RunSummaryModel(
        hasData: cur.hasData,
        todayDistanceMeters: cur.todayDistanceMeters,
        todayMovingSeconds: cur.todayMovingSeconds,
        todayRunsCount: cur.todayRunsCount,
        todaySteps: cachedTodaySteps,
        monthDistanceMeters: cur.monthDistanceMeters,
        monthMovingSeconds: cur.monthMovingSeconds,
        monthRunsCount: cur.monthRunsCount,
        monthSteps: cur.monthSteps + delta,
        latestRun: cur.latestRun,
      ),
    );
  }

  Future<RunSummaryModel> _fetch(String? userId) async {
    final cachedSteps =
        await ref.read(stridioNativeServiceProvider).getCachedTodaySteps();
    final now = DateTime.now();
    final todayIso =
        '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    try {
      final data = await ref.read(dioClientProvider).get('/runs/summary');
      if (userId != null) {
        await ref.read(localPreferencesServiceProvider).cacheScopedJson(
          userId,
          _cacheKey,
          {...data, '_cachedLocalDate': todayIso},
        );
      }
      final rawSummary = data['summary'] as Map<String, dynamic>?;
      final remote = rawSummary != null
          ? RunSummaryModel.fromJson(rawSummary)
          : RunSummaryModel.empty;
      return _mergePendingIntoSummary(
        userId,
        remote,
        cachedTodaySteps: cachedSteps,
        cachedLocalDate: todayIso,
      );
    } catch (_) {
      return _mergePendingIntoSummary(
        userId,
        RunSummaryModel.empty,
        cachedTodaySteps: cachedSteps,
        cachedLocalDate: todayIso,
      );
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

  RunCalendarModel _mergePending(String? userId, RunCalendarModel rawRemote) {
    final now = DateTime.now();
    final todayIso =
        '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';

    // Always recompute isToday/isFuture against current device clock (stale cache fix).
    final normalizedDays = rawRemote.days
        .map(
          (d) => RunCalendarDay(
            localDate: d.localDate,
            isToday: d.localDate == todayIso,
            isFuture: d.localDate.compareTo(todayIso) > 0,
            hasRun: d.hasRun,
            runsCount: d.runsCount,
            distanceMeters: d.distanceMeters,
            movingSeconds: d.movingSeconds,
            caloriesBurned: d.caloriesBurned,
            steps: d.steps,
            avgPaceSecondsPerKm: d.avgPaceSecondsPerKm,
          ),
        )
        .toList();

    final remote = RunCalendarModel(
      year: rawRemote.year,
      month: rawRemote.month,
      todayLocalDate: todayIso,
      monthTotals: rawRemote.monthTotals,
      days: normalizedDays,
    );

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
    int extraSteps = 0;
    for (final p in pending) {
      extraDist += p.distanceMeters;
      extraMoving += p.movingSeconds;
      extraCal += p.caloriesBurned;
      extraSteps += p.steps;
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
      final steps = d.steps + list.fold<int>(0, (s, e) => s + e.steps);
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
        steps: steps,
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
        steps: remote.monthTotals.steps + extraSteps,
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
        steps: d.steps + run.steps,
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
          steps: current.monthTotals.steps + run.steps,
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
  final prefs = ref.read(localPreferencesServiceProvider);
  final pending = userId != null
      ? ref
          .read(runRepositoryProvider)
          .getPendingRuns(userId)
          .where((r) => r.localDate == date)
          .toList()
      : <RunModel>[];
  final cacheKey = 'runs_day_$date';

  try {
    final data = await ref.read(dioClientProvider).get(
      '/runs',
      queryParameters: {'date': date},
    );
    if (userId != null) {
      await prefs.cacheScopedJson(userId, cacheKey, data);
    }
    final raw = (data['runs'] as List?) ?? [];
    final remote =
        raw.whereType<Map<String, dynamic>>().map(RunModel.fromJson).toList();
    final seenIds = remote.map((r) => r.clientRunId).toSet();
    final uniquePending =
        pending.where((p) => !seenIds.contains(p.clientRunId)).toList();
    return [...uniquePending, ...remote];
  } catch (_) {
    if (userId == null) return pending;
    final cached = prefs.getCachedScopedJson(userId, cacheKey);
    final raw = (cached?['runs'] as List?) ?? [];
    final remote =
        raw.whereType<Map<String, dynamic>>().map(RunModel.fromJson).toList();
    final seenIds = remote.map((r) => r.clientRunId).toSet();
    final uniquePending =
        pending.where((p) => !seenIds.contains(p.clientRunId)).toList();
    return [...uniquePending, ...remote];
  }
});

final evoPaceSelectedDateProvider = StateProvider<String>((ref) {
  final now = DateTime.now();
  return '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
});

final evoPaceDashboardMonthProvider = StateProvider<DateTime>((ref) {
  final now = DateTime.now();
  return DateTime(now.year, now.month, 1);
});

class EvoPaceDashboardNotifier extends AsyncNotifier<EvoPaceDashboardModel> {
  @override
  Future<EvoPaceDashboardModel> build() async {
    final auth = ref.watch(authProvider);
    final selectedDate = ref.watch(evoPaceSelectedDateProvider);
    final monthDt = ref.watch(evoPaceDashboardMonthProvider);
    final now = DateTime.now();
    final todayIso =
        '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';

    if (auth.status != AuthStatus.authenticated) {
      return EvoPaceDashboardModel(
        todayLocalDate: todayIso,
        selectedDate: selectedDate,
        year: monthDt.year,
        month: monthDt.month,
        dayStats: EvoPaceDayStats(localDate: selectedDate),
        monthStats: EvoPaceMonthStats(year: monthDt.year, month: monthDt.month),
        personalRecords: const EvoPaceRecords(),
      );
    }

    final userId = auth.user?.id;
    final prefs = ref.read(localPreferencesServiceProvider);
    final dashCacheKey =
        'evopace_dash_${selectedDate}_${monthDt.year}_${monthDt.month}';

    final cachedTodaySteps =
        await ref.read(stridioNativeServiceProvider).getCachedTodaySteps();

    if (userId != null) {
      final cached = prefs.getCachedScopedJson(userId, dashCacheKey);
      if (cached != null && cached['dashboard'] is Map<String, dynamic>) {
        final base = EvoPaceDashboardModel.fromJson(
          cached['dashboard'] as Map<String, dynamic>,
        );
        unawaited(_silentRefresh(userId, selectedDate, monthDt, todayIso, dashCacheKey));
        return _mergeLocalIntoDashboard(
          base,
          userId: userId,
          selectedDate: selectedDate,
          monthDt: monthDt,
          todayIso: todayIso,
          cachedTodaySteps: cachedTodaySteps,
        );
      }
    }

    return _fetchDashboard(
      userId: userId,
      selectedDate: selectedDate,
      monthDt: monthDt,
      todayIso: todayIso,
      dashCacheKey: dashCacheKey,
      cachedTodaySteps: cachedTodaySteps,
    );
  }

  Future<void> _silentRefresh(
    String userId,
    String selectedDate,
    DateTime monthDt,
    String todayIso,
    String dashCacheKey,
  ) async {
    try {
      final cachedTodaySteps =
          await ref.read(stridioNativeServiceProvider).getCachedTodaySteps();
      final fresh = await _fetchDashboard(
        userId: userId,
        selectedDate: selectedDate,
        monthDt: monthDt,
        todayIso: todayIso,
        dashCacheKey: dashCacheKey,
        cachedTodaySteps: cachedTodaySteps,
      );
      if (ref.read(evoPaceSelectedDateProvider) == selectedDate &&
          ref.read(evoPaceDashboardMonthProvider) == monthDt) {
        state = AsyncValue.data(fresh);
      }
    } catch (_) {}
  }

  Future<EvoPaceDashboardModel> _fetchDashboard({
    required String? userId,
    required String selectedDate,
    required DateTime monthDt,
    required String todayIso,
    required String dashCacheKey,
    required int cachedTodaySteps,
  }) async {
    final prefs = ref.read(localPreferencesServiceProvider);
    EvoPaceDashboardModel? base;
    try {
      final data = await ref.read(dioClientProvider).get(
        '/runs/dashboard',
        queryParameters: {
          'date': selectedDate,
          'year': monthDt.year,
          'month': monthDt.month,
        },
      );
      if (userId != null) {
        await prefs.cacheScopedJson(userId, dashCacheKey, data);
      }
      base = EvoPaceDashboardModel.fromJson(
        data['dashboard'] as Map<String, dynamic>,
      );
    } catch (_) {
      if (userId != null) {
        final cached = prefs.getCachedScopedJson(userId, dashCacheKey);
        if (cached != null && cached['dashboard'] is Map<String, dynamic>) {
          base = EvoPaceDashboardModel.fromJson(
            cached['dashboard'] as Map<String, dynamic>,
          );
        }
      }
    }

    final remote = base ??
        EvoPaceDashboardModel(
          todayLocalDate: todayIso,
          selectedDate: selectedDate,
          year: monthDt.year,
          month: monthDt.month,
          dayStats: EvoPaceDayStats(localDate: selectedDate),
          monthStats: EvoPaceMonthStats(
            year: monthDt.year,
            month: monthDt.month,
            dailySeries: List.generate(
              DateTime(monthDt.year, monthDt.month + 1, 0).day,
              (i) {
                final d =
                    '${monthDt.year.toString().padLeft(4, '0')}-${monthDt.month.toString().padLeft(2, '0')}-${(i + 1).toString().padLeft(2, '0')}';
                return EvoPaceDailyPoint(day: i + 1, localDate: d);
              },
            ),
          ),
          personalRecords: const EvoPaceRecords(),
        );

    return _mergeLocalIntoDashboard(
      remote,
      userId: userId,
      selectedDate: selectedDate,
      monthDt: monthDt,
      todayIso: todayIso,
      cachedTodaySteps: cachedTodaySteps,
    );
  }

  EvoPaceDashboardModel _mergeLocalIntoDashboard(
    EvoPaceDashboardModel remote, {
    required String? userId,
    required String selectedDate,
    required DateTime monthDt,
    required String todayIso,
    required int cachedTodaySteps,
  }) {
    if (userId == null) return remote;
    final pending = ref.read(runRepositoryProvider).getPendingRuns(userId);
    final seenRemoteIds = remote.dayStats.sessions.map((r) => r.clientRunId).toSet();

    final monthPrefix =
        '${monthDt.year.toString().padLeft(4, '0')}-${monthDt.month.toString().padLeft(2, '0')}';
    final dayPending = pending
        .where((p) => p.localDate == selectedDate && !seenRemoteIds.contains(p.clientRunId))
        .toList();
    final monthPending =
        pending.where((p) => p.localDate.startsWith(monthPrefix)).toList();

    final mergedDaySessions = [...dayPending, ...remote.dayStats.sessions];
    final dayDist = remote.dayStats.distanceMeters +
        dayPending.fold<int>(0, (s, e) => s + e.distanceMeters);
    final rawDaySteps = remote.dayStats.steps +
        dayPending.fold<int>(0, (s, e) => s + e.steps);
    final daySteps = selectedDate == todayIso
        ? math.max(rawDaySteps, cachedTodaySteps)
        : rawDaySteps;
    final dayMov = remote.dayStats.movingSeconds +
        dayPending.fold<int>(0, (s, e) => s + e.movingSeconds);
    final dayCal = remote.dayStats.caloriesBurned +
        dayPending.fold<int>(0, (s, e) => s + e.caloriesBurned);
    final dayRuns = remote.dayStats.runsCount +
        dayPending.where((e) => e.activityType == EvoPaceActivityType.run).length;
    final dayWalks = remote.dayStats.walksCount +
        dayPending.where((e) => e.activityType == EvoPaceActivityType.walk).length;

    final pendingByDate = <String, List<RunModel>>{};
    for (final p in monthPending) {
      pendingByDate.putIfAbsent(p.localDate, () => []).add(p);
    }
    final updatedSeries = remote.monthStats.dailySeries.map((pt) {
      final extra = pendingByDate[pt.localDate];
      final extraStepsFromPending =
          extra?.fold<int>(0, (s, e) => s + e.steps) ?? 0;
      final rawPointSteps = pt.steps + extraStepsFromPending;
      final finalPointSteps = pt.localDate == todayIso
          ? math.max(rawPointSteps, cachedTodaySteps)
          : rawPointSteps;
      if ((extra == null || extra.isEmpty) && finalPointSteps == pt.steps) {
        return pt;
      }
      return EvoPaceDailyPoint(
        day: pt.day,
        localDate: pt.localDate,
        distanceMeters: pt.distanceMeters +
            (extra?.fold<int>(0, (s, e) => s + e.distanceMeters) ?? 0),
        steps: finalPointSteps,
        movingSeconds: pt.movingSeconds +
            (extra?.fold<int>(0, (s, e) => s + e.movingSeconds) ?? 0),
        caloriesBurned: pt.caloriesBurned +
            (extra?.fold<int>(0, (s, e) => s + e.caloriesBurned) ?? 0),
        sessionsCount: pt.sessionsCount + (extra?.length ?? 0),
      );
    }).toList();

    final monthDist = remote.monthStats.distanceMeters +
        monthPending.fold<int>(0, (s, e) => s + e.distanceMeters);
    final extraTodayStepsForMonth = monthPrefix == todayIso.substring(0, 7)
        ? math.max(
            0,
            cachedTodaySteps -
                remote.monthStats.dailySeries
                    .where((pt) => pt.localDate == todayIso)
                    .fold<int>(0, (s, pt) => s + pt.steps),
          )
        : 0;
    final monthSteps = remote.monthStats.steps +
        monthPending.fold<int>(0, (s, e) => s + e.steps) +
        extraTodayStepsForMonth;

    var bestDist = remote.personalRecords.bestRunDistanceMeters;
    var bestTitle = remote.personalRecords.bestRunTitle;
    var bestDate = remote.personalRecords.bestRunLocalDate;
    for (final p in pending) {
      if (p.distanceMeters > bestDist) {
        bestDist = p.distanceMeters;
        bestTitle = p.title;
        bestDate = p.localDate;
      }
    }
    final maxStepsCandidate = math.max(daySteps, cachedTodaySteps);
    final bestSteps = maxStepsCandidate > remote.personalRecords.bestDaySteps
        ? maxStepsCandidate
        : remote.personalRecords.bestDaySteps;
    final bestStepsDate = maxStepsCandidate > remote.personalRecords.bestDaySteps
        ? (daySteps >= cachedTodaySteps ? selectedDate : todayIso)
        : remote.personalRecords.bestDayStepsLocalDate;

    final pendingRunsCount = pending
        .where((e) => e.activityType == EvoPaceActivityType.run)
        .length;
    final pendingDist =
        pending.fold<int>(0, (s, e) => s + e.distanceMeters);
    final pendingMov =
        pending.fold<int>(0, (s, e) => s + e.movingSeconds);
    final pendingCal =
        pending.fold<int>(0, (s, e) => s + e.caloriesBurned);

    RunModel? latestSession = remote.latestSession;
    if (pending.isNotEmpty) {
      final sortedPending = [...pending]
        ..sort((a, b) => b.startedAt.compareTo(a.startedAt));
      if (latestSession == null ||
          sortedPending.first.startedAt.isAfter(latestSession.startedAt)) {
        latestSession = sortedPending.first;
      }
    }

    return EvoPaceDashboardModel(
      todayLocalDate: todayIso,
      selectedDate: remote.selectedDate,
      year: remote.year,
      month: remote.month,
      dayStats: EvoPaceDayStats(
        localDate: selectedDate,
        distanceMeters: dayDist,
        steps: daySteps,
        movingSeconds: dayMov,
        caloriesBurned: dayCal,
        runsCount: dayRuns,
        walksCount: dayWalks,
        sessionsCount: mergedDaySessions.length,
        avgPaceSecondsPerKm: dayDist > 10 && dayMov > 0
            ? (dayMov / (dayDist / 1000.0)).round()
            : 0,
        sessions: mergedDaySessions,
      ),
      monthStats: EvoPaceMonthStats(
        year: remote.monthStats.year,
        month: remote.monthStats.month,
        distanceMeters: monthDist,
        steps: monthSteps,
        movingSeconds: remote.monthStats.movingSeconds +
            monthPending.fold<int>(0, (s, e) => s + e.movingSeconds),
        caloriesBurned: remote.monthStats.caloriesBurned +
            monthPending.fold<int>(0, (s, e) => s + e.caloriesBurned),
        runsCount: remote.monthStats.runsCount +
            monthPending
                .where((e) => e.activityType == EvoPaceActivityType.run)
                .length,
        walksCount: remote.monthStats.walksCount +
            monthPending
                .where((e) => e.activityType == EvoPaceActivityType.walk)
                .length,
        sessionsCount: remote.monthStats.sessionsCount + monthPending.length,
        prevMonthDistanceMeters: remote.monthStats.prevMonthDistanceMeters,
        prevMonthSteps: remote.monthStats.prevMonthSteps,
        distanceDeltaPercent: remote.monthStats.prevMonthDistanceMeters > 0
            ? double.parse(
                (((monthDist - remote.monthStats.prevMonthDistanceMeters) /
                            remote.monthStats.prevMonthDistanceMeters) *
                        100)
                    .toStringAsFixed(1),
              )
            : remote.monthStats.distanceDeltaPercent,
        dailySeries: updatedSeries,
      ),
      personalRecords: EvoPaceRecords(
        bestRunDistanceMeters: bestDist,
        bestRunLocalDate: bestTitle != null ? bestDate : null,
        bestRunTitle: bestTitle,
        secondBestRunDistanceMeters:
            remote.personalRecords.secondBestRunDistanceMeters,
        secondBestRunLocalDate: remote.personalRecords.secondBestRunLocalDate,
        bestDaySteps: bestSteps,
        bestDayStepsLocalDate: bestStepsDate,
        bestPaceSecondsPerKm: remote.personalRecords.bestPaceSecondsPerKm,
      ),
      latestSession: latestSession,
      lifetimeStats: EvoPaceLifetimeStats(
        totalRuns: remote.lifetimeStats.totalRuns + pendingRunsCount,
        totalSessions: remote.lifetimeStats.totalSessions + pending.length,
        totalDistanceMeters:
            remote.lifetimeStats.totalDistanceMeters + pendingDist,
        totalMovingSeconds:
            remote.lifetimeStats.totalMovingSeconds + pendingMov,
        totalCalories: remote.lifetimeStats.totalCalories + pendingCal,
        totalCompletedTasks: remote.lifetimeStats.totalCompletedTasks,
        activeTaskDaysCount: remote.lifetimeStats.activeTaskDaysCount,
        joinedGroupsCount: remote.lifetimeStats.joinedGroupsCount,
      ),
    );
  }
}

final evoPaceDashboardProvider =
    AsyncNotifierProvider<EvoPaceDashboardNotifier, EvoPaceDashboardModel>(
  EvoPaceDashboardNotifier.new,
);
