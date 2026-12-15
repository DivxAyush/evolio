import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/plan_model.dart';
import '../models/task_model.dart';
import 'auth_provider.dart';
import 'core_providers.dart';

final planFilterStatusProvider = StateProvider<String>((ref) => 'ACTIVE');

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
    final data = await ref.read(dioClientProvider).get(
      '/plans',
      queryParameters: {
        if (status != null && status.isNotEmpty) 'status': status,
      },
    );
    final rawList = (data['plans'] as List?) ?? [];
    return rawList
        .whereType<Map<String, dynamic>>()
        .map(PlanModel.fromJson)
        .toList();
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
    ref.invalidateSelf();
    ref.invalidate(planDetailsProvider(planId));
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
    required String planId,
    required String name,
    required String tag,
    required String description,
    required TaskCategory category,
    String? mediaId,
    TaskNutrition? nutrition,
    required bool reminderEnabled,
    String? reminderTime,
  }) async {
    final data = await _ref.read(dioClientProvider).post(
      '/plans/$planId/tasks',
      data: {
        'name': name.trim(),
        'tag': tag.trim(),
        'description': description.trim(),
        'category': category.apiValue,
        if (mediaId != null) 'mediaId': mediaId,
        if (category == TaskCategory.food && nutrition != null && nutrition.hasAnyValue)
          'nutrition': nutrition.toJson(),
        'reminderEnabled': reminderEnabled,
        'reminderTime': reminderEnabled ? reminderTime : null,
      },
    );
    final task = TaskModel.fromJson(data['task'] as Map<String, dynamic>);
    _ref.invalidate(planTasksProvider(planId));
    _ref.invalidate(planDetailsProvider(planId));
    _ref.invalidate(plansProvider);
    return task;
  }

  Future<({TaskModel task, bool takesEffectTomorrow})> updateTask({
    required String taskId,
    required String planId,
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
      if (category == TaskCategory.food && nutrition != null && nutrition.hasAnyValue)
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
    _ref.invalidate(planTasksProvider(planId));
    _ref.invalidate(taskDetailsProvider(taskId));
    return (task: task, takesEffectTomorrow: takesEffectTomorrow);
  }

  Future<void> archiveTask({
    required String taskId,
    required String planId,
  }) async {
    await _ref.read(dioClientProvider).delete('/tasks/$taskId');
    _ref.invalidate(planTasksProvider(planId));
    _ref.invalidate(planDetailsProvider(planId));
    _ref.invalidate(plansProvider);
  }
}
