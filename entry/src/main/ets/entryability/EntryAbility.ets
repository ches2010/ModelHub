import { AbilityConstant, UIAbility, Want, common } from '@kit.AbilityKit';
import { window } from '@kit.ArkUI';
import { BusinessError } from '@kit.BasicServicesKit';
import { Log } from '../common/Logger';
import { Settings } from '../service/Settings';
import { Store } from '../service/Store';
import { DlMgr } from '../service/DownloadManager';

export default class EntryAbility extends UIAbility {
  onCreate(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    Log.i('EntryAbility', 'onCreate');
    // 供所有页面共享的应用上下文
    AppStorage.setOrCreate<common.UIAbilityContext>('appContext', this.context);
    Store.init(this.context);
    DlMgr.init(this.context);
    Settings.load(this.context).catch((err: BusinessError) => {
      Log.e('EntryAbility', 'settings load failed: ' + JSON.stringify(err));
    });
  }

  onDestroy(): void {
    Log.i('EntryAbility', 'onDestroy');
  }

  onWindowStageCreate(windowStage: window.WindowStage): void {
    windowStage.loadContent('pages/Index').catch((err: BusinessError) => {
      Log.e('EntryAbility', 'loadContent failed: ' + JSON.stringify(err));
    });
  }

  onWindowStageDestroy(): void {
    Log.i('EntryAbility', 'onWindowStageDestroy');
  }

  onForeground(): void {
    Log.i('EntryAbility', 'onForeground');
  }

  onBackground(): void {
    Log.i('EntryAbility', 'onBackground');
  }
}
