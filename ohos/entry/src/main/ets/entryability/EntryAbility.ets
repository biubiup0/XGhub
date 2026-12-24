
import { FlutterAbility, FlutterEngine } from '@ohos/flutter_ohos';
import { GeneratedPluginRegistrant } from '../plugins/GeneratedPluginRegistrant';
import AbilityConstant from '@ohos.app.ability.AbilityConstant';
import Want from '@ohos.app.ability.Want';
import { BusinessError } from '@kit.BasicServicesKit';

export default class EntryAbility extends FlutterAbility {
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
  }
}
