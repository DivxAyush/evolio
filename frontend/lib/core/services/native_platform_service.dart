import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class NativePlatformService {
  NativePlatformService._();

  static const MethodChannel _stridioChannel =
      MethodChannel('com.trivon.evolio/stridio');
  static const MethodChannel _iconChannel =
      MethodChannel('com.trivon.evolio/app_icon');
  static const MethodChannel _paymentsChannel =
      MethodChannel('com.trivon.evolio/payments');

  static bool get _isAndroid => !kIsWeb && Platform.isAndroid;

  static Future<bool> checkCameraPermission() async {
    if (!_isAndroid) return true;
    try {
      final granted =
          await _stridioChannel.invokeMethod<bool>('checkCameraPermission');
      return granted ?? true;
    } catch (_) {
      return true;
    }
  }

  static Future<void> openAppSettings() async {
    if (!_isAndroid) return;
    try {
      await _stridioChannel.invokeMethod<void>('openAppSettings');
    } catch (_) {}
  }

  static Future<void> syncProLauncherIcon(bool isPro) async {
    if (!_isAndroid) return;
    try {
      await _iconChannel.invokeMethod<bool>('setProIcon', {'isPro': isPro});
    } catch (_) {}
  }

  static Future<List<String>> getInstalledUpiApps() async {
    if (!_isAndroid) return const [];
    try {
      final list = await _paymentsChannel
          .invokeMethod<List<dynamic>>('getInstalledUpiApps');
      return (list ?? const []).whereType<String>().toList();
    } catch (_) {
      return const [];
    }
  }

  static Future<bool> launchUpiIntent({
    required String uri,
    String? packageName,
  }) async {
    if (!_isAndroid) return false;
    try {
      final ok = await _paymentsChannel.invokeMethod<bool>('launchUpiIntent', {
        'uri': uri,
        if (packageName != null) 'packageName': packageName,
      });
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> openExternalUrl(String url) async {
    if (!_isAndroid) return false;
    try {
      final ok = await _paymentsChannel.invokeMethod<bool>('openExternalUrl', {
        'url': url,
      });
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }
}
