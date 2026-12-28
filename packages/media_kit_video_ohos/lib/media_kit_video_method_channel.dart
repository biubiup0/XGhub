import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'media_kit_video_platform_interface.dart';

/// An implementation of [MediaKitVideoPlatform] that uses method channels.
class MethodChannelMediaKitVideo extends MediaKitVideoPlatform {
  /// The method channel used to interact with the native platform.
  @visibleForTesting
  final methodChannel = const MethodChannel('media_kit_video');

  @override
  Future<String?> getPlatformVersion() async {
    final version = await methodChannel.invokeMethod<String>('getPlatformVersion');
    return version;
  }
}
