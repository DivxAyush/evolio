import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../shared/providers/auth_provider.dart';
import '../shared/providers/core_providers.dart';
import 'evopace_groups_model.dart';

class EvoGroupsNotifier extends AsyncNotifier<List<EvoGroupSummary>> {
  static const _cacheKey = 'evo_groups';

  @override
  Future<List<EvoGroupSummary>> build() async {
    final auth = ref.watch(authProvider);
    final user = auth.user;
    if (auth.status != AuthStatus.authenticated ||
        user == null ||
        user.isAdmin ||
        !user.isProActive) {
      return const [];
    }
    final cached = ref
        .read(localPreferencesServiceProvider)
        .getCachedScopedJson(user.id, _cacheKey);
    if (cached != null) {
      unawaited(silentRefresh());
      return _parseGroups(cached);
    }
    return _fetch(user.id);
  }

  List<EvoGroupSummary> _parseGroups(Map<String, dynamic> data) {
    final raw = (data['groups'] as List?) ?? [];
    return raw
        .whereType<Map<String, dynamic>>()
        .map(EvoGroupSummary.fromJson)
        .toList();
  }

  Future<List<EvoGroupSummary>> _fetch(String? userId) async {
    try {
      final data = await ref.read(dioClientProvider).get('/groups');
      if (userId != null) {
        await ref
            .read(localPreferencesServiceProvider)
            .cacheScopedJson(userId, _cacheKey, data);
      }
      return _parseGroups(data);
    } catch (_) {
      if (userId != null) {
        final cached = ref
            .read(localPreferencesServiceProvider)
            .getCachedScopedJson(userId, _cacheKey);
        if (cached != null) return _parseGroups(cached);
      }
      return const [];
    }
  }

  Future<void> refresh() async {
    final auth = ref.read(authProvider);
    if (auth.status != AuthStatus.authenticated ||
        !(auth.user?.isProActive ?? false)) {
      state = const AsyncValue.data([]);
      return;
    }
    state = const AsyncValue.loading();
    state = AsyncValue.data(await _fetch(auth.user?.id));
  }

  Future<void> silentRefresh() async {
    final auth = ref.read(authProvider);
    if (auth.status != AuthStatus.authenticated ||
        !(auth.user?.isProActive ?? false)) {
      return;
    }
    try {
      final fresh = await _fetch(auth.user?.id);
      state = AsyncValue.data(fresh);
    } catch (_) {}
  }

  Future<EvoGroupSummary> createGroup(String name) async {
    final data = await ref.read(dioClientProvider).post(
      '/groups',
      data: {'name': name.trim()},
    );
    final created =
        EvoGroupSummary.fromJson(data['group'] as Map<String, dynamic>);
    final current = [...(state.valueOrNull ?? const <EvoGroupSummary>[])];
    current.insert(0, created);
    state = AsyncValue.data(current);
    return created;
  }
}

final evoGroupsProvider =
    AsyncNotifierProvider<EvoGroupsNotifier, List<EvoGroupSummary>>(
        EvoGroupsNotifier.new);

class EvoGroupDetailNotifier
    extends AutoDisposeFamilyAsyncNotifier<EvoGroupDetail, String> {
  bool _disposed = false;

  @override
  Future<EvoGroupDetail> build(String arg) async {
    _disposed = false;
    ref.onDispose(() => _disposed = true);
    final userId = ref.read(userProvider)?.id;
    final prefs = ref.read(localPreferencesServiceProvider);
    final cacheKey = 'evo_group_$arg';

    if (userId != null) {
      final cached = prefs.getCachedScopedJson(userId, cacheKey);
      if (cached != null && cached['group'] is Map<String, dynamic>) {
        unawaited(_silentRefresh(arg, userId, cacheKey));
        return EvoGroupDetail.fromJson(
          cached['group'] as Map<String, dynamic>,
        );
      }
    }

    return _fetch(arg, userId, cacheKey);
  }

  Future<void> _silentRefresh(
    String groupId,
    String userId,
    String cacheKey,
  ) async {
    try {
      final fresh = await _fetch(groupId, userId, cacheKey);
      if (!_disposed) {
        state = AsyncValue.data(fresh);
      }
    } catch (_) {}
  }

  Future<EvoGroupDetail> _fetch(
    String groupId,
    String? userId,
    String cacheKey,
  ) async {
    final prefs = ref.read(localPreferencesServiceProvider);
    try {
      final data = await ref.read(dioClientProvider).get('/groups/$groupId');
      if (userId != null) {
        await prefs.cacheScopedJson(userId, cacheKey, data);
      }
      return EvoGroupDetail.fromJson(data['group'] as Map<String, dynamic>);
    } catch (_) {
      if (userId != null) {
        final cached = prefs.getCachedScopedJson(userId, cacheKey);
        if (cached != null && cached['group'] is Map<String, dynamic>) {
          return EvoGroupDetail.fromJson(
            cached['group'] as Map<String, dynamic>,
          );
        }
      }
      rethrow;
    }
  }
}

final evoGroupDetailProvider = AsyncNotifierProvider.autoDispose
    .family<EvoGroupDetailNotifier, EvoGroupDetail, String>(
  EvoGroupDetailNotifier.new,
);

class PendingGroupInvitesNotifier
    extends AsyncNotifier<List<EvoGroupPendingInvite>> {
  static const _cacheKey = 'evo_group_invites';

  @override
  Future<List<EvoGroupPendingInvite>> build() async {
    final auth = ref.watch(authProvider);
    final user = auth.user;
    if (auth.status != AuthStatus.authenticated ||
        user == null ||
        user.isAdmin) {
      return const [];
    }
    return _fetch(user.id);
  }

  List<EvoGroupPendingInvite> _parseInvites(Map<String, dynamic> data) {
    final raw = (data['invites'] as List?) ?? [];
    return raw
        .whereType<Map<String, dynamic>>()
        .map(EvoGroupPendingInvite.fromJson)
        .toList();
  }

  Future<List<EvoGroupPendingInvite>> _fetch(String? userId) async {
    try {
      final data =
          await ref.read(dioClientProvider).get('/groups/invites/pending');
      if (userId != null) {
        await ref
            .read(localPreferencesServiceProvider)
            .cacheScopedJson(userId, _cacheKey, data);
      }
      return _parseInvites(data);
    } catch (_) {
      if (userId != null) {
        final cached = ref
            .read(localPreferencesServiceProvider)
            .getCachedScopedJson(userId, _cacheKey);
        if (cached != null) return _parseInvites(cached);
      }
      return const [];
    }
  }

  Future<void> silentRefresh() async {
    final auth = ref.read(authProvider);
    if (auth.status != AuthStatus.authenticated ||
        auth.user == null ||
        auth.user!.isAdmin) {
      return;
    }
    try {
      state = AsyncValue.data(await _fetch(auth.user!.id));
    } catch (_) {}
  }

  Future<void> respondInvite(String inviteId, {required bool accept}) async {
    await ref.read(dioClientProvider).post(
      '/groups/invites/$inviteId/respond',
      data: {'action': accept ? 'ACCEPT' : 'DECLINE'},
    );
    final current = [
      ...(state.valueOrNull ?? const <EvoGroupPendingInvite>[])
    ];
    current.removeWhere((i) => i.id == inviteId);
    state = AsyncValue.data(current);
    if (accept) {
      unawaited(ref.read(evoGroupsProvider.notifier).silentRefresh());
    }
  }
}

final pendingGroupInvitesProvider = AsyncNotifierProvider<
    PendingGroupInvitesNotifier, List<EvoGroupPendingInvite>>(
  PendingGroupInvitesNotifier.new,
);

class EvoGroupsController {
  EvoGroupsController(this._ref);
  final Ref _ref;

  Future<List<UserLookupCandidate>> lookupUsers(String code) async {
    final trimmed = code.trim().toUpperCase();
    if (trimmed.length < 3) return const [];
    final data = await _ref
        .read(dioClientProvider)
        .get('/groups/lookup', queryParameters: {'code': trimmed});
    final raw = (data['users'] as List?) ?? [];
    return raw
        .whereType<Map<String, dynamic>>()
        .map(UserLookupCandidate.fromJson)
        .toList();
  }

  Future<void> inviteMember({
    required String groupId,
    required String targetUserId,
  }) async {
    await _ref.read(dioClientProvider).post(
      '/groups/$groupId/invite',
      data: {'targetUserId': targetUserId},
    );
    _ref.invalidate(evoGroupDetailProvider(groupId));
  }

  Future<void> removeOrLeave({
    required String groupId,
    required String memberId,
  }) async {
    await _ref
        .read(dioClientProvider)
        .delete('/groups/$groupId/members/$memberId');
    _ref.invalidate(evoGroupDetailProvider(groupId));
    unawaited(_ref.read(evoGroupsProvider.notifier).silentRefresh());
  }
}

final evoGroupsControllerProvider = Provider<EvoGroupsController>((ref) {
  return EvoGroupsController(ref);
});
