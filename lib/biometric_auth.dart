import 'dart:io';

import 'package:flutter/services.dart';

enum BiometricAuthOutcome { success, canceled, failed, unavailable }

class BiometricSupport {
  const BiometricSupport({this.face = false, this.fingerprint = false});

  static const none = BiometricSupport();

  final bool face;
  final bool fingerprint;

  bool get available => face || fingerprint;
}

/// HarmonyOS system biometric prompt used only for the protected-admin switch.
class BiometricAuth {
  const BiometricAuth._();

  static const _channel = MethodChannel('duanju/device');

  static bool get _supported => Platform.operatingSystem == 'ohos';

  static Future<BiometricSupport> support() async {
    if (!_supported) return BiometricSupport.none;
    try {
      final data = await _channel.invokeMapMethod<String, dynamic>(
        'biometricSupport',
      );
      return BiometricSupport(
        face: data?['face'] == true,
        fingerprint: data?['fingerprint'] == true,
      );
    } catch (_) {
      return BiometricSupport.none;
    }
  }

  static Future<BiometricAuthOutcome> authenticate({
    required String title,
  }) async {
    if (!_supported) return BiometricAuthOutcome.unavailable;
    try {
      final data = await _channel.invokeMapMethod<String, dynamic>(
        'biometricAuthenticate',
        {'title': title},
      );
      if (data?['authenticated'] == true) {
        return BiometricAuthOutcome.success;
      }
      if (data?['canceled'] == true) {
        return BiometricAuthOutcome.canceled;
      }
      if (data?['unavailable'] == true) {
        return BiometricAuthOutcome.unavailable;
      }
      return BiometricAuthOutcome.failed;
    } on MissingPluginException {
      return BiometricAuthOutcome.unavailable;
    } catch (_) {
      return BiometricAuthOutcome.failed;
    }
  }
}
