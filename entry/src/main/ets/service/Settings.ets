import { preferences } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';
import { Const } from '../common/Constants';
import { Log } from '../common/Logger';

/**
 * 轻量配置存储（Access Token / 并发数 / 默认版本）
 */
export class Settings {
  private static prefs: preferences.Preferences | undefined = undefined;
  private static tokenValue: string = '';
  private static concurrencyValue: number = 2;
  private static revisionValue: string = 'master';
  private static loaded: boolean = false;
  private static loading: Promise<void> | undefined = undefined;

  /** 多次调用共享同一个加载过程，避免并发重复创建 preferences 实例 */
  static load(ctx: common.UIAbilityContext): Promise<void> {
    if (Settings.loaded) {
      return Promise.resolve();
    }
    if (Settings.loading !== undefined) {
      return Settings.loading;
    }
    Settings.loading = Settings.doLoad(ctx);
    return Settings.loading;
  }

  private static async doLoad(ctx: common.UIAbilityContext): Promise<void> {
    try {
      Settings.prefs = await preferences.getPreferences(ctx, Const.PREF_NAME);
      Settings.tokenValue = Settings.readStr('token', '');
      Settings.concurrencyValue = Settings.readNum('concurrency', 2);
      Settings.revisionValue = Settings.readStr('revision', 'master');
      Settings.loaded = true;
      Log.i('Settings', 'loaded, token=' + (Settings.tokenValue.length > 0 ? 'yes' : 'no'));
    } catch (e) {
      Log.e('Settings', 'load failed');
    }
  }

  static get token(): string {
    return Settings.tokenValue;
  }

  static get concurrency(): number {
    return Settings.concurrencyValue;
  }

  static get revision(): string {
    return Settings.revisionValue;
  }

  static get ready(): boolean {
    return Settings.loaded;
  }

  static async setToken(value: string): Promise<void> {
    Settings.tokenValue = value.trim();
    await Settings.put('token', Settings.tokenValue);
  }

  static async setConcurrency(value: number): Promise<void> {
    Settings.concurrencyValue = value;
    await Settings.put('concurrency', value);
  }

  static async setRevision(value: string): Promise<void> {
    const v: string = value.trim();
    Settings.revisionValue = v.length > 0 ? v : 'master';
    await Settings.put('revision', Settings.revisionValue);
  }

  private static readStr(key: string, dft: string): string {
    const p: preferences.Preferences | undefined = Settings.prefs;
    if (p === undefined) {
      return dft;
    }
    const v: preferences.ValueType = p.getSync(key, dft);
    if (typeof v === 'string') {
      return v as string;
    }
    return dft;
  }

  private static readNum(key: string, dft: number): number {
    const p: preferences.Preferences | undefined = Settings.prefs;
    if (p === undefined) {
      return dft;
    }
    const v: preferences.ValueType = p.getSync(key, dft);
    if (typeof v === 'number') {
      return v as number;
    }
    return dft;
  }

  private static async put(key: string, value: preferences.ValueType): Promise<void> {
    const p: preferences.Preferences | undefined = Settings.prefs;
    if (p === undefined) {
      return;
    }
    try {
      await p.put(key, value);
      await p.flush();
    } catch (e) {
      Log.e('Settings', 'put failed: ' + key);
    }
  }
}
