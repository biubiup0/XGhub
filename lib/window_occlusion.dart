import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Keeps the video visible while another app window only covers part of it.
///
/// HarmonyOS sends a paused lifecycle state when a floating chat window takes
/// focus even though the player is still on screen. The native side reports
/// the window occlusion state so playback can continue underneath it.
abstract final class WindowOcclusion {
  static const _channel = MethodChannel('duanju/window_occlusion');
  static final ValueNotifier<bool> partial = ValueNotifier<bool>(false);
  static var _started = false;

  static Future<void> start() async {
    if (_started) return;
    _started = true;
    if (Platform.operatingSystem != 'ohos') return;
    _channel.setMethodCallHandler((call) async {
      if (call.method != 'occlusion') return;
      final arguments = call.arguments;
      if (arguments is Map && arguments['partial'] is bool) {
        partial.value = arguments['partial'] as bool;
      }
    });
    try {
      final initial = await _channel.invokeMethod<bool>('isPartial');
      if (initial != null) partial.value = initial;
    } catch (_) {}
  }
}
