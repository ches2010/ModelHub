import { hilog } from '@kit.PerformanceAnalysisKit';

export class Log {
  private static readonly DOMAIN: number = 0x0666;

  static i(tag: string, msg: string): void {
    hilog.info(Log.DOMAIN, tag, '%{public}s', msg);
  }

  static w(tag: string, msg: string): void {
    hilog.warn(Log.DOMAIN, tag, '%{public}s', msg);
  }

  static e(tag: string, msg: string): void {
    hilog.error(Log.DOMAIN, tag, '%{public}s', msg);
  }
}
