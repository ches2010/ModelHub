import { fileIo as fs } from '@kit.CoreFileKit';
import { common } from '@kit.AbilityKit';
import { Log } from '../common/Logger';

/**
 * 沙箱文件管理：models/ 与 datasets/ 两个根目录
 */
export class Store {
  static filesDir: string = '';

  static init(ctx: common.UIAbilityContext): void {
    Store.filesDir = ctx.filesDir;
    Store.ensureDir(Store.filesDir + '/models');
    Store.ensureDir(Store.filesDir + '/datasets');
  }

  static repoDir(kind: string, ns: string, name: string): string {
    const sub: string = kind === 'dataset' ? 'datasets' : 'models';
    return Store.filesDir + '/' + sub + '/' + ns + '__' + name;
  }

  static targetPath(kind: string, ns: string, name: string, filePath: string): string {
    return Store.repoDir(kind, ns, name) + '/' + filePath;
  }

  static ensureDir(dir: string): void {
    try {
      if (!fs.accessSync(dir)) {
        fs.mkdirSync(dir, true);
      }
    } catch (e) {
      Log.e('Store', 'mkdir failed: ' + dir);
    }
  }

  static ensureParent(filePath: string): void {
    const idx: number = filePath.lastIndexOf('/');
    if (idx > 0) {
      Store.ensureDir(filePath.substring(0, idx));
    }
  }

  static exists(path: string): boolean {
    try {
      return fs.accessSync(path);
    } catch (e) {
      return false;
    }
  }

  static fileSize(path: string): number {
    try {
      const st: fs.Stat = fs.statSync(path);
      return st.size;
    } catch (e) {
      return 0;
    }
  }

  static dirSize(dir: string, depth: number, budget: number[]): number {
    if (depth > 8 || budget[0] <= 0) {
      return 0;
    }
    let total: number = 0;
    try {
      const names: string[] = fs.listFileSync(dir);
      for (let i = 0; i < names.length; i++) {
        if (budget[0] <= 0) {
          break;
        }
        budget[0] = budget[0] - 1;
        const path: string = dir + '/' + names[i];
        try {
          const st: fs.Stat = fs.statSync(path);
          if (st.isDirectory()) {
            total += Store.dirSize(path, depth + 1, budget);
          } else {
            total += st.size;
          }
        } catch (e) {
          Log.w('Store', 'stat failed ' + path);
        }
      }
    } catch (e) {
      return total;
    }
    return total;
  }

  /** 最多统计 20000 个条目，超过则返回已统计部分，避免大仓库拖死 UI */
  static totalSize(): number {
    return Store.dirSize(Store.filesDir + '/models', 0, [20000])
      + Store.dirSize(Store.filesDir + '/datasets', 0, [20000]);
  }
}
