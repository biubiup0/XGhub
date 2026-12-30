import 'dart:async';

import 'app_device.dart';

class ScreenAwake {
  static int _holders = 0;

  static void acquire() {
    _holders++;
    if (_holders == 1) unawaited(AppDevice.keepScreenOn(true));
  }

  static void release() {
    if (_holders == 0) return;
    _holders--;
    if (_holders == 0) unawaited(AppDevice.keepScreenOn(false));
  }
}
