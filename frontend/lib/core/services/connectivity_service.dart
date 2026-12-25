import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class ConnectivityState {
  const ConnectivityState({
    this.isOnline = true,
    this.hasInitialized = false,
  });

  final bool isOnline;
  final bool hasInitialized;

  ConnectivityState copyWith({
    bool? isOnline,
    bool? hasInitialized,
  }) {
    return ConnectivityState(
      isOnline: isOnline ?? this.isOnline,
      hasInitialized: hasInitialized ?? this.hasInitialized,
    );
  }
}

class ConnectivityNotifier extends Notifier<ConnectivityState> {
  static const MethodChannel _methodChannel =
      MethodChannel('com.trivon.evolio/connectivity');
  static const EventChannel _eventChannel =
      EventChannel('com.trivon.evolio/connectivity_events');

  StreamSubscription<dynamic>? _sub;

  @override
  ConnectivityState build() {
    if (!kIsWeb && Platform.isAndroid) {
      _attachNativeStream();
      unawaited(_probeInitial());
    }
    ref.onDispose(() {
      _sub?.cancel();
      _sub = null;
    });
    return ConnectivityState(
      isOnline: true,
      hasInitialized: !(!kIsWeb && Platform.isAndroid),
    );
  }

  void _attachNativeStream() {
    _sub?.cancel();
    _sub = _eventChannel.receiveBroadcastStream().listen(
      (event) {
        if (event is bool) {
          setOnline(event);
        }
      },
      onError: (_) {},
    );
  }

  Future<void> _probeInitial() async {
    try {
      final online = await _methodChannel.invokeMethod<bool>('isOnline');
      if (online != null) {
        setOnline(online);
      } else {
        state = state.copyWith(hasInitialized: true);
      }
    } catch (_) {
      state = state.copyWith(hasInitialized: true);
    }
  }

  void setOnline(bool online) {
    if (state.hasInitialized && state.isOnline == online) return;
    state = ConnectivityState(
      isOnline: online,
      hasInitialized: true,
    );
  }

  void markOfflineFromRequest() {
    setOnline(false);
  }

  void markOnlineFromRequest() {
    if (!state.isOnline) {
      setOnline(true);
    }
  }
}

final connectivityProvider =
    NotifierProvider<ConnectivityNotifier, ConnectivityState>(
        ConnectivityNotifier.new);
