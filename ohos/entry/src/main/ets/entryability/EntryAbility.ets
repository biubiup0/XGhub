
import { FlutterAbility, FlutterEngine, MethodCall, MethodChannel, MethodResult } from '@ohos/flutter_ohos';
import { GeneratedPluginRegistrant } from '../plugins/GeneratedPluginRegistrant';
import AbilityConstant from '@ohos.app.ability.AbilityConstant';
import Want from '@ohos.app.ability.Want';
import { BusinessError } from '@kit.BasicServicesKit';
import { fileIo, picker } from '@kit.CoreFileKit';
import { audio } from '@kit.AudioKit';
import { userAuth } from '@kit.UserAuthenticationKit';
import { cryptoFramework } from '@kit.CryptoArchitectureKit';
import { display, window } from '@kit.ArkUI';

export default class EntryAbility extends FlutterAbility {
  private filePickerChannel?: MethodChannel;
  private deviceChannel?: MethodChannel;
  private occlusionChannel?: MethodChannel;
  private occlusionListening = false;
  private windowPartiallyOccluded = false;

  onCreate(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    super.onCreate(want, launchParam);
    this.applyMissionLabel();
  }

  onForeground(): void {
    super.onForeground();
    this.applyMissionLabel();
    this.setupWindowOcclusion();
  }

  private applyMissionLabel(): void {
    this.context.setMissionLabel('XGhub').then(() => {
      console.info('XGhub: mission label set');
    }).catch((error: BusinessError) => {
      console.error(`XGhub: mission label failed: ${error.code} ${error.message}`);
    });
  }

  configureFlutterEngine(flutterEngine: FlutterEngine) {
    super.configureFlutterEngine(flutterEngine)
    GeneratedPluginRegistrant.registerWith(flutterEngine)
    this.filePickerChannel = new MethodChannel(
      flutterEngine.dartExecutor.getBinaryMessenger(),
      'duanju/file_picker',
    );
    this.filePickerChannel.setMethodCallHandler({
      onMethodCall: (call: MethodCall, result: MethodResult): void => {
        if (call.method === 'pickZip') {
          this.pickZip(result);
          return;
        }
        if (call.method === 'pickImage') {
          this.pickImage(result);
          return;
        }
        result.notImplemented();
      },
    });
    this.deviceChannel = new MethodChannel(
      flutterEngine.dartExecutor.getBinaryMessenger(),
      'duanju/device',
    );
    this.deviceChannel.setMethodCallHandler({
      onMethodCall: (call: MethodCall, result: MethodResult): void => {
        this.handleDeviceCall(call, result);
      },
    });
    this.occlusionChannel = new MethodChannel(
      flutterEngine.dartExecutor.getBinaryMessenger(),
      'duanju/window_occlusion',
    );
    this.occlusionChannel.setMethodCallHandler({
      onMethodCall: (call: MethodCall, result: MethodResult): void => {
        if (call.method === 'isPartial') {
          result.success(this.windowPartiallyOccluded);
          return;
        }
        result.notImplemented();
      },
    });
  }

  private setupWindowOcclusion(): void {
    if (this.occlusionListening) return;
    this.occlusionListening = true;
    window.getLastWindow(this.context).then((mainWindow) => {
      try {
        mainWindow.on('occlusionStateChanged', (state: window.OcclusionState) => {
          this.windowPartiallyOccluded = state === window.OcclusionState.PARTIAL_OCCLUSION;
          this.occlusionChannel?.invokeMethod('occlusion', {
            'partial': this.windowPartiallyOccluded,
          });
        });
      } catch (error) {
        this.occlusionListening = false;
        const failure = error as BusinessError;
        console.error(`XGhub: window occlusion listener failed: ${failure.code} ${failure.message}`);
      }
    }).catch((error: BusinessError) => {
      this.occlusionListening = false;
      console.error(`XGhub: get window for occlusion failed: ${error.code} ${error.message}`);
    });
  }

  private async pickZip(result: MethodResult): Promise<void> {
    try {
      const options = new picker.DocumentSelectOptions();
      options.maxSelectNumber = 1;
      options.fileSuffixFilters = ['Zip 压缩包|.zip'];
      const documentPicker = new picker.DocumentViewPicker(this.context);
      const uris = await documentPicker.select(options);
      if (uris.length === 0) {
        result.success(null);
        return;
      }
      const destination = `${this.context.cacheDir}/xghub-module-upload.zip`;
      const source = fileIo.openSync(uris[0], fileIo.OpenMode.READ_ONLY);
      try {
        fileIo.copyFileSync(source.fd, destination, 0);
      } finally {
        fileIo.closeSync(source);
      }
      result.success(destination);
    } catch (error) {
      const failure = error as BusinessError;
      console.error(`XGhub: pick zip failed: ${failure.code} ${failure.message}`);
      result.error('pick_failed', failure.message ?? String(error), null);
    }
  }

  private async pickImage(result: MethodResult): Promise<void> {
    try {
      const options = new picker.DocumentSelectOptions();
      options.maxSelectNumber = 1;
      options.fileSuffixFilters = ['图片|.jpg,.jpeg,.png,.webp,.bmp'];
      const documentPicker = new picker.DocumentViewPicker(this.context);
      const uris = await documentPicker.select(options);
      if (uris.length === 0) {
        result.success(null);
        return;
      }
      let extension = '.img';
      const plain = uris[0].split('?')[0];
      const dot = plain.lastIndexOf('.');
      if (dot >= 0) {
        const raw = plain.substring(dot + 1).toLowerCase();
        if (raw === 'jpg' || raw === 'jpeg' || raw === 'png' || raw === 'webp' || raw === 'bmp') {
          extension = `.${raw}`;
        }
      }
      const destination = `${this.context.cacheDir}/xghub-avatar-upload${extension}`;
      const source = fileIo.openSync(uris[0], fileIo.OpenMode.READ_ONLY);
      try {
        fileIo.copyFileSync(source.fd, destination, 0);
      } finally {
        fileIo.closeSync(source);
      }
      result.success(destination);
    } catch (error) {
      const failure = error as BusinessError;
      console.error(`XGhub: pick image failed: ${failure.code} ${failure.message}`);
      result.error('pick_failed', failure.message ?? String(error), null);
    }
  }

  private handleDeviceCall(call: MethodCall, result: MethodResult): void {
    switch (call.method) {
      case 'getBrightness':
        this.getBrightness(result);
        break;
      case 'setBrightness':
        this.setBrightness(call, result);
        break;
      case 'resetBrightness':
        this.resetBrightness(result);
        break;
      case 'keepScreenOn':
        this.setKeepScreenOn(call, result);
        break;
      case 'exitApp':
        this.exitApp(result);
        break;
      case 'volume':
        this.getVolume(result);
        break;
      case 'setVolume':
        this.setVolume(call, result);
        break;
      case 'biometricSupport':
        this.getBiometricSupport(result);
        break;
      case 'biometricAuthenticate':
        this.authenticateBiometric(call, result);
        break;
      default:
        result.notImplemented();
    }
  }

  private fingerprintAvailable(): boolean {
    try {
      userAuth.getAvailableStatus(
        userAuth.UserAuthType.FINGERPRINT,
        userAuth.AuthTrustLevel.ATL2,
      );
      return true;
    } catch (_) {
      // Not supported, not enrolled, or permission unavailable: fall back to PIN.
      return false;
    }
  }

  private getBiometricSupport(result: MethodResult): void {
    result.success({'fingerprint': this.fingerprintAvailable()});
  }

  private async authenticateBiometric(call: MethodCall, result: MethodResult): Promise<void> {
    const requestedTitle = call.argument('title') as string | undefined;
    const title = requestedTitle && requestedTitle.trim().length > 0
      ? requestedTitle.trim()
      : '验证管理员身份';
    if (!this.fingerprintAvailable()) {
      result.success({'authenticated': false, 'unavailable': true});
      return;
    }
    let settled = false;
    try {
      const challenge = (await cryptoFramework.createRandom().generateRandom(32)).data;
      const authParam: userAuth.AuthParam = {
        challenge: challenge,
        authType: [userAuth.UserAuthType.FINGERPRINT],
        authTrustLevel: userAuth.AuthTrustLevel.ATL2,
      };
      const widgetParam: userAuth.WidgetParam = {'title': title};
      const instance = userAuth.getUserAuthInstance(authParam, widgetParam);
      instance.on('result', {
        onResult: (outcome: userAuth.UserAuthResult): void => {
          if (settled) return;
          settled = true;
          if (outcome.result === userAuth.UserAuthResultCode.SUCCESS) {
            result.success({'authenticated': true});
            return;
          }
          result.success({
            'authenticated': false,
            'canceled': outcome.result === userAuth.UserAuthResultCode.CANCELED,
            'unavailable':
              outcome.result === userAuth.UserAuthResultCode.NOT_ENROLLED,
          });
        },
      });
      instance.start();
    } catch (error) {
      if (!settled) {
        settled = true;
        result.success({'authenticated': false, 'unavailable': true});
      }
      const failure = error as BusinessError;
      console.error(`XGhub: biometric auth failed: ${failure.code} ${failure.message}`);
    }
  }

  private async getBrightness(result: MethodResult): Promise<void> {
    try {
      const mainWindow = await window.getLastWindow(this.context);
      let brightness = mainWindow.getWindowProperties().brightness;
      if (brightness < 0) {
        try {
          const info = display.getBrightnessInfo(display.getDefaultDisplaySync().id);
          if (info.brightnessPosition !== undefined) {
            brightness = info.brightnessPosition;
          }
        } catch (_) {
          // Fall back to a mid-range value when the display service is unavailable.
        }
      }
      if (brightness < 0) brightness = 0.5;
      result.success(Math.max(0, Math.min(1, brightness)));
    } catch (error) {
      const failure = error as BusinessError;
      console.error(`XGhub: get brightness failed: ${failure.code} ${failure.message}`);
      result.error('brightness_failed', failure.message ?? String(error), null);
    }
  }

  private async setBrightness(call: MethodCall, result: MethodResult): Promise<void> {
    try {
      const value = call.argument('brightness') as number;
      if (typeof value !== 'number' || !Number.isFinite(value)) {
        result.error('invalid_arg', 'Missing brightness value', null);
        return;
      }
      const mainWindow = await window.getLastWindow(this.context);
      await mainWindow.setWindowBrightness(Math.max(0.01, Math.min(1, value)));
      result.success(null);
    } catch (error) {
      const failure = error as BusinessError;
      console.error(`XGhub: set brightness failed: ${failure.code} ${failure.message}`);
      result.error('brightness_failed', failure.message ?? String(error), null);
    }
  }

  private async resetBrightness(result: MethodResult): Promise<void> {
    try {
      const mainWindow = await window.getLastWindow(this.context);
      await mainWindow.setWindowBrightness(-1);
      result.success(null);
    } catch (error) {
      const failure = error as BusinessError;
      console.error(`XGhub: reset brightness failed: ${failure.code} ${failure.message}`);
      result.error('brightness_failed', failure.message ?? String(error), null);
    }
  }

  private async setKeepScreenOn(call: MethodCall, result: MethodResult): Promise<void> {
    try {
      const enabled = call.argument('enabled') as boolean;
      if (typeof enabled !== 'boolean') {
        result.error('invalid_arg', 'Missing enabled value', null);
        return;
      }
      const mainWindow = await window.getLastWindow(this.context);
      await mainWindow.setWindowKeepScreenOn(enabled);
      result.success(null);
    } catch (error) {
      const failure = error as BusinessError;
      console.error(`XGhub: set keep screen on failed: ${failure.code} ${failure.message}`);
      result.error('keep_screen_on_failed', failure.message ?? String(error), null);
    }
  }

  private async exitApp(result: MethodResult): Promise<void> {
    try {
      result.success(null);
      await this.context.terminateSelf();
    } catch (error) {
      const failure = error as BusinessError;
      console.error(`XGhub: exit failed: ${failure.code} ${failure.message}`);
      result.error('exit_failed', failure.message ?? String(error), null);
    }
  }

  private async getVolume(result: MethodResult): Promise<void> {
    try {
      const manager = audio.getAudioManager();
      const maximum = await manager.getMaxVolume(audio.AudioVolumeType.MEDIA);
      if (maximum <= 0) {
        result.success(null);
        return;
      }
      const current = await manager.getVolume(audio.AudioVolumeType.MEDIA);
      result.success(Math.max(0, Math.min(1, current / maximum)));
    } catch (error) {
      const failure = error as BusinessError;
      console.error(`XGhub: get volume failed: ${failure.code} ${failure.message}`);
      result.error('volume_failed', failure.message ?? String(error), null);
    }
  }

  private async setVolume(call: MethodCall, result: MethodResult): Promise<void> {
    try {
      const value = call.argument('volume') as number;
      if (typeof value !== 'number' || !Number.isFinite(value)) {
        result.error('invalid_arg', 'Missing volume value', null);
        return;
      }
      const manager = audio.getAudioManager();
      const maximum = await manager.getMaxVolume(audio.AudioVolumeType.MEDIA);
      if (maximum <= 0) {
        result.success(null);
        return;
      }
      const target = Math.round(Math.max(0, Math.min(1, value)) * maximum);
      await manager.setVolume(audio.AudioVolumeType.MEDIA, target);
      result.success(null);
    } catch (error) {
      const failure = error as BusinessError;
      console.error(`XGhub: set volume failed: ${failure.code} ${failure.message}`);
      result.error('volume_failed', failure.message ?? String(error), null);
    }
  }
}
