/// This file is a part of media_kit (https://github.com/media-kit/media-kit).
///
/// Copyright © 2021 & onwards, Hitesh Kumar Saini <saini123hitesh@gmail.com>.
/// All rights reserved.
/// Use of this source code is governed by MIT license that can be found in the LICENSE file.
import 'dart:io';
import 'dart:async';
import 'dart:collection';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';
import 'package:synchronized/synchronized.dart';

import 'package:media_kit/media_kit.dart';

import 'package:media_kit_video/src/utils/query_decoders.dart';
import 'package:media_kit_video/src/video_controller/platform_video_controller.dart';

/// {@template ohos_video_controller}
///
/// OhosVideoController
/// ------------------
///
/// The [PlatformVideoController] implementation based on native JNI & C/C++ used on HarmonyOS.
///
/// {@endtemplate}
class OhosVideoController extends PlatformVideoController {
  /// Whether [OhosVideoController] is supported on the current platform or not.
  static bool get supported => Platform.isOhos;

  /// Pointer address to the global object reference of `ohos.view.Surface` i.e. `(intptr_t)(*ohos.view.Surface)`. 
  final ValueNotifier<int?> wid = ValueNotifier<int?>(null);

  /// [Lock] used to synchronize [onLoadHooks], [onUnloadHooks] & [subscription].
  final lock = Lock();

  NativePlayer get platform => player.platform as NativePlayer;

  Future<void> setProperty(String key, String value) async {
    await platform.setProperty(key, value, waitForInitialization: false);
  }

  Future<void> setProperties(Map<String, String> properties) async {
    for (final entry in properties.entries) {
      await setProperty(entry.key, entry.value);
    }
  }

  /// Listener for updating the --wid property.
  Future<void> widListener() {
    return lock.synchronized(() async {
      final width = rect.value?.width.toInt() ?? 1;
      final height = rect.value?.height.toInt() ?? 1;
      final ohosSurfaceSizeValue = [width, height].join('x');
      final widValue = wid.value?.toString() ?? '0';
      // When --wid is 0, vo=null is required to avoid SIGSEGV.
      final voValue = widValue == '0' ? 'null' : configuration.vo!;
      final vidValue = widValue == '0' ? 'no' : 'auto';

      // It is important to re-initialize --vo after --ohos-surface-size.
      await setProperty('vo', 'null');
      print("widlistener监听:${ohosSurfaceSizeValue}");
      await setProperties(
        {
          // ORDER IS IMPORTANT.  854x480
          'openharmony-surface-size': ohosSurfaceSizeValue,
          // 'openharmony-surface-size': '800x400',
          'wid': widValue,
          'vo': voValue,
          // It is important to re-initialize --vid in-case of hardware decoding
          'vid': vidValue,
        },
      );
      // Preserve the current position. Seeking to zero here reset resume playback
      // back to the start whenever the OHOS video surface was re-initialized.
      await player.seek(player.state.position);
    });
  }

  /// [StreamSubscription] for listening to video [Rect].
  StreamSubscription<VideoParams>? videoParamsSubscription;

  /// {@macro ohos_video_controller}
  OhosVideoController._(
      super.player,
      super.configuration,
      ) {
    wid.addListener(widListener);
    videoParamsSubscription = player.stream.videoParams.listen(
          (event) => lock.synchronized(() async {
        final int width;
        final int height;
        if (event.rotate == 0 || event.rotate == 180) {
          width = event.dw ?? 0;
          height = event.dh ?? 0;
        } else {
          // width & height are swapped for 90 or 270 degrees rotation.
          width = event.dh ?? 0;
          height = event.dw ?? 0;
        }

        final isZero = width == 0 || height == 0;
        final isSame = width == rect.value?.width.toInt() &&
            height == rect.value?.height.toInt();
        if (isZero || isSame) {
          return;
        }

        final handle = await player.handle;
        print("ohos_controller:surface:${width}");

        // HarmonyOS修复：先更新rect，再通知native端，避免闪烁
        // 这样可以确保Flutter端的Texture widget先知道新尺寸，然后再调整native surface
        rect.value = Rect.fromLTWH(
          0.0,
          0.0,
          width.toDouble(),
          height.toDouble(),
        );

        // 延迟通知native端更新surface大小，确保Flutter端先完成更新
        await Future.delayed(const Duration(milliseconds: 16)); // 延迟一帧

        await _channel.invokeMethod(
          'VideoOutputManager.SetSurfaceSize',
          {
            'handle': handle.toString(),
            'width': width.toString(),
            'height': height.toString(),
          },
        );

        if (!waitUntilFirstFrameRenderedCompleter.isCompleted) {
          waitUntilFirstFrameRenderedCompleter.complete();
        }

        // 延迟调用widListener，确保surface大小更新完成后再设置wid
        await Future.delayed(const Duration(milliseconds: 16)); // 再延迟一帧
        widListener();
      }),
    );
  }

  /// {@macro ohos_video_controller}
  static Future<PlatformVideoController> create(
      Player player,
      VideoControllerConfiguration configuration,
      ) async {
    Future<String> getDefaultHwdec() async {
      // 对于HarmonyOS平台，默认使用软件渲染以确保兼容性
      // print("video兼容鸿蒙");
      bool hw = configuration.enableHardwareAcceleration;
      final bool isEmulator = await _channel.invokeMethod('Utils.IsEmulator');
      if (isEmulator) {
        hw = false;
        debugPrint('media_kit: Emulator detected on HarmonyOS.');
        debugPrint('media_kit: Enforcing S/W rendering.');
      }
      // HarmonyOS平台默认使用软件解码以提高兼容性
      return hw ? 'auto-safe' : 'no';
    }

    // Update [configuration] to have default values.
    print("ohos_controller--配置b：${configuration.vo}");
    configuration = configuration.copyWith(
      vo: configuration.vo ?? 'gpu', // 为HarmonyOS设置特定的vo
      hwdec: configuration.hwdec ?? await getDefaultHwdec(),
      // hwdec:'no',
    );
    print("ohos_controller--配置a：${configuration.vo}");

    // Retrieve the native handle of the [Player].
    final handle = await player.handle;
    // Return the existing [VideoController] if it's already created.
    if (_controllers.containsKey(handle)) {
      return _controllers[handle]!;
    }

    // In case no video-decoders are found, this means media_kit_libs_***_audio is being used.
    // Thus, --vid=no is required to prevent libmpv from trying to decode video (otherwise bad things may happen).
    //
    // Search for common H264 decoder to check if video support is available.
    final decoders = await queryDecoders(handle);
    if (!decoders.contains('h264')) {
      throw UnsupportedError(
        '[VideoController] is not available.'
            ' '
            'Please use media_kit_libs_***_video instead of media_kit_libs_***_audio.',
      );
    }

    // Creation:
    final controller = OhosVideoController._(
      player,
      configuration,
    );

    // Register [_dispose] for execution upon [Player.dispose].
    player.platform?.release.add(controller._dispose);

    // Store the [VideoController] in the [_controllers].
    _controllers[handle] = controller;

    await _channel.invokeMethod(
      'VideoOutputManager.Create',
      {
        'handle': handle.toString(),
      },
    );
    // print("ohos_real:视频输出创建：${handle.toString()}");
    await controller.setProperties(
      {
        // It is necessary to set vo=null here to avoid SIGSEGV, --wid must be assigned before vo=ohos is set.
        'vo': 'gpu',
        'hwdec': configuration.hwdec!,
        'vid': 'auto',
        // 'ao':'no',
        'opengl-es': 'yes',
        'force-window': 'yes',
        'gpu-context': 'openharmony',
        'sub-use-margins': 'no',
        'sub-font-provider': 'none',
        'sub-scale-with-window': 'yes',
        'hwdec-codecs': 'h264,hevc,mpeg4,mpeg2video,vp8,vp9,av1',
        'vd-lavc-dr':"no",
        "gpu-dumb-mode":"yes",
        "demuxer-max-bytes":"2048k",
        "cache-secs":"20"
        // HarmonyOS特定参数
        // 'gpu-api': 'vulkan',
      },
    );

    // Return the [PlatformVideoController].
    print("ohos_controller:${controller.configuration.vo}");
    return controller;
  }

  /// Sets the required size of the video output.
  /// This may yield substantial performance improvements if a small [width] & [height] is specified.
  ///
  /// Remember:
  /// * "Premature optimization is the root of all evil"
  /// * "With great power comes great responsibility"
  @override
  Future<void> setSize({
    int? width,
    int? height,
  }) {
    // HarmonyOS平台暂不支持动态设置视频大小
    throw UnsupportedError(
      '[OhosVideoController.setSize] is not available on HarmonyOS',
    );
  }

  /// Disposes the instance. Releases allocated resources back to the system.
  Future<void> _dispose() async {
    super.dispose();
    wid.dispose();
    wid.removeListener(widListener);
    await videoParamsSubscription?.cancel();
    final handle = await player.handle;
    _controllers.remove(handle);
    await _channel.invokeMethod(
      'VideoOutputManager.Dispose',
      {
        'handle': handle.toString(),
      },
    );
  }

  /// Currently created [OhosVideoController].
  static final _controllers = HashMap<int, OhosVideoController>();

  /// [MethodChannel] for invoking platform specific native implementation.
  static final _channel =
  const MethodChannel('com.alexmercerind/media_kit_video')
    ..setMethodCallHandler(
          (MethodCall call) async {
        try {
          debugPrint(call.method.toString());
          debugPrint(call.arguments.toString());
          switch (call.method) {
            case 'VideoOutput.Resize':
              {
                // Notify about updated texture ID & [Rect].
                final int handle = call.arguments['handle'];
                final Rect rect = Rect.fromLTWH(
                  call.arguments['rect']['left'] * 1.0,
                  call.arguments['rect']['top'] * 1.0,
                  call.arguments['rect']['width'] * 1.0,
                  call.arguments['rect']['height'] * 1.0,
                );
                final int id = call.arguments['id'];
                final int wid = call.arguments['wid'];
                debugPrint("VideoOutput.Resize: id: ${id} -- wid: ${wid}");
                _controllers[handle]?.rect.value = rect;
                _controllers[handle]?.id.value = id;
                _controllers[handle]?.wid.value = wid;
                break;
              }
            case 'VideoOutput.WaitUntilFirstFrameRenderedNotify':
              {
                // Notify about updated texture ID & [Rect].
                final int handle = call.arguments['handle'];
                debugPrint(handle.toString());
                // Notify about the first frame being rendered.
                final completer = _controllers[handle]
                    ?.waitUntilFirstFrameRenderedCompleter;
                if (!(completer?.isCompleted ?? true)) {
                  completer?.complete();
                }
                break;
              }
            default:
              {
                break;
              }
          }
        } catch (exception, stacktrace) {
          debugPrint(exception.toString());
          debugPrint(stacktrace.toString());
        }
      },
    );
}