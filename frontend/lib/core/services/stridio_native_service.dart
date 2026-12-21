import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import '../../shared/models/run_model.dart';

class StridioPermissionStatus {
  const StridioPermissionStatus({
    required this.foregroundGranted,
    required this.fineGranted,
    required this.backgroundGranted,
    required this.gpsEnabled,
    this.batteryIgnored = true,
  });

  final bool foregroundGranted;
  final bool fineGranted;
  final bool backgroundGranted;
  final bool gpsEnabled;
  final bool batteryIgnored;

  bool get canTrack => foregroundGranted && gpsEnabled;

  factory StridioPermissionStatus.fromMap(Map<dynamic, dynamic>? raw) {
    if (raw == null) {
      return const StridioPermissionStatus(
        foregroundGranted: false,
        fineGranted: false,
        backgroundGranted: false,
        gpsEnabled: false,
        batteryIgnored: true,
      );
    }
    return StridioPermissionStatus(
      foregroundGranted: (raw['foregroundGranted'] as bool?) ?? false,
      fineGranted: (raw['fineGranted'] as bool?) ?? false,
      backgroundGranted: (raw['backgroundGranted'] as bool?) ?? false,
      gpsEnabled: (raw['gpsEnabled'] as bool?) ?? false,
      batteryIgnored: (raw['batteryIgnored'] as bool?) ?? true,
    );
  }
}

class StridioNativeService {
  static const _methodChannel = MethodChannel('com.trivon.evolio/stridio');
  static const _eventChannel = EventChannel('com.trivon.evolio/stridio_events');

  bool get _isAndroid => !kIsWeb && Platform.isAndroid;

  Stream<ActiveRunSnapshot>? _stream;

  Stream<ActiveRunSnapshot> get snapshotStream {
    if (!_isAndroid) {
      return const Stream.empty();
    }
    _stream ??= _eventChannel.receiveBroadcastStream().map((event) {
      if (event is String && event.isNotEmpty) {
        try {
          final parsed = jsonDecode(event) as Map<String, dynamic>;
          return ActiveRunSnapshot.fromJson(parsed);
        } catch (_) {}
      }
      return const ActiveRunSnapshot();
    });
    return _stream!;
  }

  Future<StridioPermissionStatus> checkPermissions() async {
    if (!_isAndroid) {
      return const StridioPermissionStatus(
        foregroundGranted: false,
        fineGranted: false,
        backgroundGranted: false,
        gpsEnabled: false,
      );
    }
    final res = await _methodChannel
        .invokeMethod<Map<dynamic, dynamic>>('checkLocationPermissions');
    return StridioPermissionStatus.fromMap(res);
  }

  Future<StridioPermissionStatus> requestPermissions() async {
    if (!_isAndroid) return checkPermissions();
    final res = await _methodChannel
        .invokeMethod<Map<dynamic, dynamic>>('requestLocationPermissions');
    return StridioPermissionStatus.fromMap(res);
  }

  Future<void> openLocationSettings() async {
    if (!_isAndroid) return;
    await _methodChannel.invokeMethod('openLocationSettings');
  }

  Future<void> openAppSettings() async {
    if (!_isAndroid) return;
    await _methodChannel.invokeMethod('openAppSettings');
  }

  Future<void> requestIgnoreBatteryOptimization() async {
    if (!_isAndroid) return;
    await _methodChannel.invokeMethod('requestIgnoreBatteryOptimization');
  }

  Future<bool> saveImageToGallery(
    Uint8List bytes, {
    String? fileName,
  }) async {
    if (!_isAndroid) return false;
    final ok = await _methodChannel.invokeMethod<bool>('saveImageToGallery', {
      'bytes': bytes,
      if (fileName != null) 'fileName': fileName,
    });
    return ok ?? false;
  }

  Future<String> shareRunCard(
    Uint8List bytes, {
    required String target, // 'whatsapp', 'instagram_story', 'system'
    String? fileName,
  }) async {
    if (!_isAndroid) return 'unsupported';
    final res = await _methodChannel.invokeMethod<String>('shareRunCard', {
      'bytes': bytes,
      'target': target,
      if (fileName != null) 'fileName': fileName,
    });
    return res ?? 'chooser';
  }

  Future<({double lat, double lng})?> getLastKnownPosition() async {
    if (!_isAndroid) return null;
    final res = await _methodChannel
        .invokeMethod<Map<dynamic, dynamic>>('getLastKnownPosition');
    if (res == null) return null;
    final lat = (res['lat'] as num?)?.toDouble();
    final lng = (res['lng'] as num?)?.toDouble();
    if (lat == null || lng == null) return null;
    return (lat: lat, lng: lng);
  }

  Future<({double lat, double lng})?> getCurrentPosition() async {
    if (!_isAndroid) return null;
    try {
      final res = await _methodChannel
          .invokeMethod<Map<dynamic, dynamic>>('getCurrentPosition');
      if (res != null) {
        final lat = (res['lat'] as num?)?.toDouble();
        final lng = (res['lng'] as num?)?.toDouble();
        if (lat != null && lng != null) return (lat: lat, lng: lng);
      }
    } catch (_) {}
    return getLastKnownPosition();
  }

  Future<void> startRun({
    required double weightKg,
    required String clientRunId,
  }) async {
    if (!_isAndroid) return;
    await _methodChannel.invokeMethod('startRun', {
      'weightKg': weightKg,
      'clientRunId': clientRunId,
    });
  }

  Future<void> pauseRun() async {
    if (!_isAndroid) return;
    await _methodChannel.invokeMethod('pauseRun');
  }

  Future<void> resumeRun() async {
    if (!_isAndroid) return;
    await _methodChannel.invokeMethod('resumeRun');
  }

  Future<ActiveRunSnapshot?> stopRun() async {
    if (!_isAndroid) return null;
    final raw = await _methodChannel.invokeMethod<String>('stopRun');
    if (raw == null || raw.isEmpty) return null;
    try {
      return ActiveRunSnapshot.fromJson(
        jsonDecode(raw) as Map<String, dynamic>,
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> discardRun() async {
    if (!_isAndroid) return;
    await _methodChannel.invokeMethod('discardRun');
  }

  Future<ActiveRunSnapshot?> getActiveSnapshot() async {
    if (!_isAndroid) return null;
    final raw =
        await _methodChannel.invokeMethod<String>('getActiveRunSnapshot');
    if (raw == null || raw.isEmpty) return null;
    try {
      final snap = ActiveRunSnapshot.fromJson(
        jsonDecode(raw) as Map<String, dynamic>,
      );
      return snap.isActive ? snap : null;
    } catch (_) {
      return null;
    }
  }
}
