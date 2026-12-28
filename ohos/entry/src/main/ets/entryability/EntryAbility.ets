
import { FlutterAbility, FlutterEngine, MethodCall, MethodChannel, MethodResult } from '@ohos/flutter_ohos';
import { GeneratedPluginRegistrant } from '../plugins/GeneratedPluginRegistrant';
import AbilityConstant from '@ohos.app.ability.AbilityConstant';
import Want from '@ohos.app.ability.Want';
import { BusinessError } from '@kit.BasicServicesKit';
import { fileIo, picker } from '@kit.CoreFileKit';

export default class EntryAbility extends FlutterAbility {
  private filePickerChannel?: MethodChannel;

  onCreate(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    super.onCreate(want, launchParam);
    this.applyMissionLabel();
  }

  onForeground(): void {
    super.onForeground();
    this.applyMissionLabel();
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
        if (call.method !== 'pickZip') {
          result.notImplemented();
          return;
        }
        this.pickZip(result);
      },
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
}
