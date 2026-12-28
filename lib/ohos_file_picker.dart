import 'dart:io';

import 'package:flutter/services.dart';

const _channel = MethodChannel('duanju/file_picker');

Future<String?> pickOhosZipFile() {
  if (Platform.operatingSystem != 'ohos') {
    throw UnsupportedError('OHOS file picker is only available on HarmonyOS');
  }
  return _channel.invokeMethod<String>('pickZip');
}

Future<String?> pickOhosImageFile() {
  if (Platform.operatingSystem != 'ohos') {
    throw UnsupportedError('OHOS image picker is only available on HarmonyOS');
  }
  return _channel.invokeMethod<String>('pickImage');
}
