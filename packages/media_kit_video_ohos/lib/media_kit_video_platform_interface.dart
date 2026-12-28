import 'package:plugin_platform_interface/plugin_platform_interface.dart';

import 'media_kit_video_method_channel.dart';

abstract class MediaKitVideoPlatform extends PlatformInterface {
  /// Constructs a MediaKitVideoPlatform.
  MediaKitVideoPlatform() : super(token: _token);

  static final Object _token = Object();

  static MediaKitVideoPlatform _instance = MethodChannelMediaKitVideo();

  /// The default instance of [MediaKitVideoPlatform] to use.
  ///
  /// Defaults to [MethodChannelMediaKitVideo].
  static MediaKitVideoPlatform get instance => _instance;

  /// Platform-specific implementations should set this with their own
  /// platform-specific class that extends [MediaKitVideoPlatform] when
  /// they register themselves.
  static set instance(MediaKitVideoPlatform instance) {
    PlatformInterface.verifyToken(instance, _token);
    _instance = instance;
  }

  Future<String?> getPlatformVersion() {
    throw UnimplementedError('platformVersion() has not been implemented.');
  }
}
