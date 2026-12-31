import 'package:flutter/services.dart';

class NativePlatformService {
  NativePlatformService._();

  static const MethodChannel _stridioChannel =
      MethodChannel('com.trivon.evolio/stridio');
  static const MethodChannel _iconChannel =
      MethodChannel('com.trivon.evolio/app_icon');
  static const MethodChannel _paymentsChannel =
      MethodChannel('com.trivon.evolio/payments');

  static Future<bool> checkCameraPermission() async {
    try {
      final granted =
          await _stridioChannel.invokeMethod<bool>('checkCameraPermission');
      return granted ?? true;
    } catch (_) {
      return true;
    }
  }

  static Future<void> openAppSettings() async {
    try {
      await _stridioChannel.invokeMethod<void>('openAppSettings');
    } catch (_) {}
  }

  static Future<void> syncProLauncherIcon(bool isPro) async {
    try {
      await _iconChannel.invokeMethod<bool>('setProIcon', {'isPro': isPro});
    } catch (_) {}
  }

  static Future<List<String>> getInstalledUpiApps() async {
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
