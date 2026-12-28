import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/errors/app_exception.dart';
import '../models/plan_model.dart';
import '../models/task_model.dart';
import 'auth_provider.dart';
import 'core_providers.dart';
import 'daily_provider.dart';
import 'nutrition_provider.dart';

final planFilterStatusProvider = StateProvider<String>((ref) => 'ACTIVE');
final tasksSyncingProvider = StateProvider<bool>((ref) => false);

final plansProvider =
    AsyncNotifierProvider<PlansNotifier, List<PlanModel>>(PlansNotifier.new);

class PlansNotifier extends AsyncNotifier<List<PlanModel>> {
  @override
  Future<List<PlanModel>> build() async {
    final auth = ref.watch(authProvider);
    if (auth.status != AuthStatus.authenticated) return [];
    final status = ref.watch(planFilterStatusProvider);
    return fetchPlans(status: status);
  }

  Future<List<PlanModel>> fetchPlans({String? status}) async {
    final userId = ref.read(userProvider)?.id;
    final cacheKey = 'plans_${status ?? 'ALL'}';
    final prefs = ref.read(localPreferencesServiceProvider);
    try {
      final data = await ref.read(dioClientProvider).get(
        '/plans',
        queryParameters: {
          if (status != null && status.isNotEmpty) 'status': status,
        },
      );
      final rawList = (data['plans'] as List?) ?? [];
      if (userId != null) {
        await prefs.cacheScopedList(userId, cacheKey, rawList);
      }
      return rawList
          .whereType<Map<String, dynamic>>()
          .map(PlanModel.fromJson)
          .toList();
    } catch (e) {
      if ((e is NetworkOfflineException || e is TimeoutAppException) &&
          userId != null) {
        final cached = prefs.getCachedScopedList(userId, cacheKey);
        if (cached != null) {
          return cached
              .whereType<Map<String, dynamic>>()
              .map(PlanModel.fromJson)
              .toList();
        }
      }
      rethrow;
    }
  }

  Future<PlanModel> createPlan({
    required String name,
    required String description,
    required int durationDays,
    required String startDate,
    String? coverMediaId,
  }) async {
    final data = await ref.read(dioClientProvider).post(
      '/plans',
      data: {
        'name': name.trim(),
        'description': description.trim(),
        'durationDays': durationDays,
        'startDate': startDate,
        if (coverMediaId != null) 'coverMediaId': coverMediaId,
      },
    );
    final created = PlanModel.fromJson(data['plan'] as Map<String, dynamic>);
    await ref
        .read(localPreferencesServiceProvider)
        .setSelectedPlanId(created.id);
    ref.read(selectedPlanIdProvider.notifier).state = created.id;
    ref.invalidateSelf();
    return created;
  }

  Future<PlanModel> updatePlan(
    String planId, {
    String? name,
    String? description,
    int? durationDays,
    String? startDate,
    String? coverMediaId,
    bool clearCoverMedia = false,
  }) async {
    final body = <String, dynamic>{};
    if (name != null) body['name'] = name.trim();
    if (description != null) body['description'] = description.trim();
    if (durationDays != null) body['durationDays'] = durationDays;
    if (startDate != null) body['startDate'] = startDate;
    if (clearCoverMedia) {
      body['coverMediaId'] = null;
    } else if (coverMediaId != null) {
      body['coverMediaId'] = coverMediaId;
    }

    final data = await ref
        .read(dioClientProvider)
        .patch('/plans/$planId', data: body);
    final updated = PlanModel.fromJson(data['plan'] as Map<String, dynamic>);
    ref.invalidateSelf();
    ref.invalidate(planDetailsProvider(planId));
    return updated;
  }

  Future<void> archivePlan(String planId) async {
    await ref.read(dioClientProvider).delete('/plans/$planId');
    final userId = ref.read(userProvider)?.id;
    await ref
        .read(localPreferencesServiceProvider)
        .clearPlanScopedCaches(userId);
    ref.invalidateSelf();
    ref.invalidate(planDetailsProvider(planId));
    ref.invalidate(todayTasksProvider);
  }
}

final selectedPlanIdProvider = StateProvider<String?>((ref) {
  return ref.read(localPreferencesServiceProvider).getSelectedPlanId();
});

final activePlanProvider = Provider<PlanModel?>((ref) {
  final plansAsync = ref.watch(plansProvider);
  final selectedId = ref.watch(selectedPlanIdProvider);
  return plansAsync.whenOrNull(data: (plans) {
    if (plans.isEmpty) return null;
    if (selectedId != null) {
      for (final p in plans) {
        if (p.id == selectedId) return p;
      }
    }
    return plans.first;
  });
});

class AllTasksNotifier extends AsyncNotifier<List<TaskModel>> {
  static const _cacheKey = 'all_tasks';

  @override
  Future<List<TaskModel>> build() async {
    final auth = ref.watch(authProvider);
    if (auth.status != AuthStatus.authenticated) return [];

    final userId = auth.user?.id;
    if (userId != null) {
      final cached = ref
          .read(localPreferencesServiceProvider)
          .getCachedScopedList(userId, _cacheKey);
      if (cached != null) {
        unawaited(silentRefresh());
        return cached
            .whereType<Map<String, dynamic>>()
            .map(TaskModel.fromJson)
            .toList();
      }
    }

    return _fetch(userId);
  }

  Future<List<TaskModel>> _fetch(String? userId) async {
    final prefs = ref.read(localPreferencesServiceProvider);
    try {
      final data = await ref.read(dioClientProvider).get('/tasks');
      final raw = (data['tasks'] as List?) ?? [];
      if (userId != null) {
        await prefs.cacheScopedList(userId, _cacheKey, raw);
      }
      return raw
          .whereType<Map<String, dynamic>>()
          .map(TaskModel.fromJson)
          .toList();
    } catch (e) {
      if ((e is NetworkOfflineException || e is TimeoutAppException) &&
          userId != null) {
        final cached = prefs.getCachedScopedList(userId, _cacheKey);
        if (cached != null) {
          return cached
              .whereType<Map<String, dynamic>>()
              .map(TaskModel.fromJson)
              .toList();
        }
      }
      rethrow;
    }
  }

  Future<void> silentRefresh() async {
    final auth = ref.read(authProvider);
    if (auth.status != AuthStatus.authenticated || auth.user?.isAdmin == true) {
      return;
    }
    Future<void>.microtask(() {
      ref.read(tasksSyncingProvider.notifier).state = true;
    });
    try {
      final fresh = await _fetch(auth.user?.id);
      state = AsyncValue.data(fresh);
    } catch (_) {
    } finally {
      Future<void>.microtask(() {
        ref.read(tasksSyncingProvider.notifier).state = false;
      });
    }
  }

  Future<void> refresh() async {
    if (!state.hasValue) {
      ref.invalidateSelf();
      await future;
      return;
    }
    await silentRefresh();
  }

  void upsertTaskLocal(TaskModel task) {
    final current = state.valueOrNull;
    if (current == null) return;
    final idx = current.indexWhere((t) => t.id == task.id);
    if (idx >= 0) {
      final next = [...current];
      next[idx] = task;
      state = AsyncValue.data(next);
    } else {
      state = AsyncValue.data([task, ...current]);
    }
  }

  void removeTaskLocal(String taskId) {
    final current = state.valueOrNull;
    if (current == null) return;
    state = AsyncValue.data(
      current.where((t) => t.id != taskId).toList(),
    );
  }
}

final allTasksProvider =
    AsyncNotifierProvider<AllTasksNotifier, List<TaskModel>>(
        AllTasksNotifier.new);

final planDetailsProvider =
    FutureProvider.family<PlanModel, String>((ref, planId) async {
  final data = await ref.read(dioClientProvider).get('/plans/$planId');
  return PlanModel.fromJson(data['plan'] as Map<String, dynamic>);
});

final planTasksProvider =
    FutureProvider.family<List<TaskModel>, String>((ref, planId) async {
  final data = await ref.read(dioClientProvider).get('/plans/$planId/tasks');
  final raw = (data['tasks'] as List?) ?? [];
  return raw.whereType<Map<String, dynamic>>().map(TaskModel.fromJson).toList();
});

final taskDetailsProvider =
    FutureProvider.family<TaskModel, String>((ref, taskId) async {
  final inMemory = ref
      .read(allTasksProvider)
      .valueOrNull
      ?.where((t) => t.id == taskId)
      .firstOrNull;
  if (inMemory != null) {
    return inMemory;
  }
  final data = await ref.read(dioClientProvider).get('/tasks/$taskId');
  return TaskModel.fromJson(data['task'] as Map<String, dynamic>);
});

final tasksControllerProvider = Provider<TasksController>((ref) {
  return TasksController(ref);
});

class TasksController {
  TasksController(this._ref);
  final Ref _ref;

  Future<TaskModel> createTask({
    String? planId,
    required String name,
    required String tag,
    required String description,
    required TaskCategory category,
    String? mediaId,
    TaskNutrition? nutrition,
    required bool reminderEnabled,
    String? reminderTime,
  }) async {
    final endpoint =
        (planId != null && planId.isNotEmpty) ? '/plans/$planId/tasks' : '/tasks';
    final data = await _ref.read(dioClientProvider).post(
      endpoint,
      data: {
        'name': name.trim(),
        'tag': tag.trim(),
        'description': description.trim(),
        'category': category.apiValue,
        if (mediaId != null) 'mediaId': mediaId,
        if (category == TaskCategory.food &&
            nutrition != null &&
            nutrition.hasAnyValue)
          'nutrition': nutrition.toJson(),
        'reminderEnabled': reminderEnabled,
        'reminderTime': reminderEnabled ? reminderTime : null,
      },
    );
    final task = TaskModel.fromJson(data['task'] as Map<String, dynamic>);
    _ref.read(allTasksProvider.notifier).upsertTaskLocal(task);
    _afterTaskMutation(task.planId, includeNutrition: category == TaskCategory.food);
    return task;
  }

  Future<({TaskModel task, bool takesEffectTomorrow})> updateTask({
    required String taskId,
    String? planId,
    required String name,
    required String tag,
    required String description,
    required TaskCategory category,
    String? mediaId,
    bool clearMedia = false,
    TaskNutrition? nutrition,
    required bool reminderEnabled,
    String? reminderTime,
  }) async {
    final body = <String, dynamic>{
      'name': name.trim(),
      'tag': tag.trim(),
      'description': description.trim(),
      'category': category.apiValue,
      if (clearMedia) 'mediaId': null else if (mediaId != null) 'mediaId': mediaId,
      if (category == TaskCategory.food &&
          nutrition != null &&
          nutrition.hasAnyValue)
        'nutrition': nutrition.toJson()
      else
        'nutrition': null,
      'reminderEnabled': reminderEnabled,
      'reminderTime': reminderEnabled ? reminderTime : null,
    };

    final data =
        await _ref.read(dioClientProvider).patch('/tasks/$taskId', data: body);
    final task = TaskModel.fromJson(data['task'] as Map<String, dynamic>);
    final takesEffectTomorrow = (data['takesEffectTomorrow'] as bool?) ?? false;
    _ref.read(allTasksProvider.notifier).upsertTaskLocal(task);
    _ref.invalidate(taskDetailsProvider(taskId));
    _afterTaskMutation(
      planId ?? task.planId,
      includeNutrition: category == TaskCategory.food,
    );
    return (task: task, takesEffectTomorrow: takesEffectTomorrow);
  }

  Future<void> archiveTask({
    required String taskId,
    String? planId,
  }) async {
    await _ref
        .read(dioClientProvider)
        .delete('/tasks/$taskId?immediate=true');
    _ref.read(allTasksProvider.notifier).removeTaskLocal(taskId);
    _ref.invalidate(taskDetailsProvider(taskId));
    _afterTaskMutation(planId);
  }

  void _afterTaskMutation(
    String? planId, {
    bool includeNutrition = true,
  }) {
    if (planId != null && planId.isNotEmpty) {
      _ref.invalidate(planTasksProvider(planId));
      _ref.invalidate(planDetailsProvider(planId));
    }
    _ref.invalidate(plansProvider);
    unawaited(_ref.read(todayTasksProvider.notifier).silentRefresh());
    unawaited(_ref.read(allTasksProvider.notifier).silentRefresh());
    if (includeNutrition) {
      unawaited(_ref.read(nutritionTodayProvider.notifier).silentRefresh());
      unawaited(_ref.read(nutritionCalendarProvider.notifier).silentRefresh());
    }
  }
}
