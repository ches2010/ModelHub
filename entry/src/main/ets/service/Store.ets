import { fileIo as fs, picker, fileShare } from '@kit.CoreFileKit';
import { common } from '@kit.AbilityKit';
import { Log } from '../common/Logger';
import { Fmt } from '../common/Format';
import { Err } from '../common/Err';
import { Settings } from './Settings';

/**
 * 下载存储层
 *
 * 两种落盘位置：
 *  - private（默认）：应用私有目录 filesDir，无需额外授权，卸载即清理
 *  - custom：用户通过目录选择器授权的公共目录（如「下载」），文件管理器可直接浏览
 *
 * 注意：系统下载服务只能写沙箱，所以 custom 模式先落到 cacheDir/pending，
 * 完成后复制到目标目录再删除临时文件。
 */
export class Store {
  static filesDir: string = '';
  static cacheDir: string = '';
  private static ctx: common.UIAbilityContext | undefined = undefined;
  private static lastErrorText: string = '';

  static init(ctx: common.UIAbilityContext): void {
    Store.ctx = ctx;
    Store.filesDir = ctx.filesDir;
    Store.cacheDir = ctx.cacheDir;
    Store.ensureDir(Store.filesDir + '/models');
    Store.ensureDir(Store.filesDir + '/datasets');
    Store.ensureDir(Store.cacheDir + '/pending');
  }

  static lastError(): string {
    return Store.lastErrorText;
  }

  static isCustom(): boolean {
    return Settings.usesCustomStorage;
  }

  static rootPath(): string {
    return Store.isCustom() ? Settings.storageUri : Store.filesDir;
  }

  static rootLabel(): string {
    if (Store.isCustom()) {
      return '公共目录';
    }
    return '应用私有目录';
  }

  /**
   * 公共目录下尝试建 <sub>/<ns__name>/ 结构；
   * 系统授权目录常常不允许创建子目录，失败就退化为「目录根 + 扁平文件名」，
   * 否则复制阶段会因父目录不存在而报 No such file or directory。
   */
  static makeDirOk(dir: string): boolean {
    try {
      if (!fs.accessSync(dir)) {
        fs.mkdirSync(dir, true);
      }
      return fs.accessSync(dir);
    } catch (e) {
      return false;
    }
  }

  static repoDir(kind: string, ns: string, name: string): string {
    const sub: string = kind === 'dataset' ? 'datasets' : 'models';
    const base: string = Store.rootPath();
    if (!Store.isCustom()) {
      return base + '/' + sub + '/' + ns + '__' + name;
    }
    const nested: string = base + '/' + sub + '/' + ns + '__' + name;
    if (Store.makeDirOk(nested)) {
      return nested;
    }
    return base;
  }

  static targetPath(kind: string, ns: string, name: string, filePath: string): string {
    const dir: string = Store.repoDir(kind, ns, name);
    if (Store.isCustom() && dir === Store.rootPath()) {
      return dir + '/' + ns + '__' + name + '_' + Fmt.shortName(filePath);
    }
    return dir + '/' + filePath;
  }

  /** 启动时清掉上次遗留的中转文件 */
  static clearPending(): void {
    const dir: string = Store.cacheDir + '/pending';
    try {
      if (!Store.exists(dir)) {
        return;
      }
      const names: string[] = fs.listFileSync(dir);
      for (let i = 0; i < names.length; i++) {
        Store.deleteTree(dir + '/' + names[i]);
      }
    } catch (e) {
      Log.w('Store', 'clearPending failed');
    }
  }

  /** 下载中转路径（custom 模式使用） */
  static workPath(itemId: string): string {
    let safe: string = '';
    for (let i = 0; i < itemId.length; i++) {
      const c: string = itemId.charAt(i);
      safe += (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9')
        || c === '.' || c === '_' || c === '-' ? c : '_';
    }
    if (safe.length > 80) {
      safe = safe.substring(safe.length - 80);
    }
    return Store.cacheDir + '/pending/' + safe + '.part';
  }

  static ensureDir(dir: string): void {
    try {
      if (!fs.accessSync(dir)) {
        fs.mkdirSync(dir, true);
      }
    } catch (e) {
      Store.lastErrorText = Err.text(e, '创建目录失败');
      Log.e('Store', 'mkdir failed: ' + dir + ' ' + Store.lastErrorText);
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

  static isDir(path: string): boolean {
    try {
      return fs.statSync(path).isDirectory();
    } catch (e) {
      return false;
    }
  }

  static fileSize(path: string): number {
    try {
      return fs.statSync(path).size;
    } catch (e) {
      return 0;
    }
  }

  /**
   * 用文件描述符复制：
   * 直接 copyFileSync(path, uri) 在 URI 目标 + 大文件下会失败（目标被创建但内容为空），
   * 这里统一 open 成 fd 再复制，并对结果做完整性校验。
   */
  private static async copyAsync(srcPath: string, destPath: string): Promise<void> {
    const src: fs.File = fs.openSync(srcPath, fs.OpenMode.READ_ONLY);
    let dst: fs.File | undefined = undefined;
    try {
      dst = fs.openSync(destPath, fs.OpenMode.READ_WRITE | fs.OpenMode.CREATE | fs.OpenMode.TRUNC);
      await fs.copyFile(src.fd, dst.fd);
    } finally {
      if (dst !== undefined) {
        fs.closeSync(dst);
      }
      fs.closeSync(src);
    }
  }

  /** 把缓存里的临时文件搬到最终位置（custom 模式） */
  static async publishAsync(src: string, dest: string): Promise<boolean> {
    try {
      Store.ensureParent(dest);
      const expect: number = Store.fileSize(src);
      await Store.copyAsync(src, dest);
      const written: number = Store.fileSize(dest);
      if (expect > 0 && written !== expect) {
        Store.lastErrorText = '写入不完整（' + written.toString() + '/' + expect.toString() + ' 字节）';
        Log.e('Store', 'publish incomplete: ' + Store.lastErrorText);
        return false;
      }
      if (Store.exists(src)) {
        fs.unlinkSync(src);
      }
      return true;
    } catch (e) {
      Store.lastErrorText = '保存到所选目录失败（' + Err.text(e, '目录不可用') + '）';
      Log.e('Store', 'publish failed: ' + Store.lastErrorText);
      return false;
    }
  }

  /** 让用户选一个目录，返回授权后的 URI（持久授权失败时仅本次会话有效） */
  static async pickDirectory(): Promise<string> {
    const ctx: common.UIAbilityContext | undefined = Store.ctx;
    if (ctx === undefined) {
      throw new Error('应用上下文未就绪');
    }
    const options: picker.DocumentSelectOptions = new picker.DocumentSelectOptions();
    options.maxSelectNumber = 1;
    options.selectMode = picker.DocumentSelectMode.FOLDER;
    const documentPicker: picker.DocumentViewPicker = new picker.DocumentViewPicker(ctx);
    const uris: string[] = await documentPicker.select(options);
    if (uris.length === 0) {
      return '';
    }
    const uri: string = uris[0];
    try {
      const policy: fileShare.PolicyInfo = {
        uri: uri,
        operationMode: fileShare.OperationMode.READ_MODE | fileShare.OperationMode.WRITE_MODE
      };
      await fileShare.persistPermission([policy]);
      Log.i('Store', 'persist permission ok');
    } catch (e) {
      Log.w('Store', 'persist permission failed: ' + Err.text(e, ''));
    }
    return uri;
  }

  /** 通过系统保存面板导出单个文件（落到「下载」等用户可见目录） */
  static async exportFile(srcPath: string, fileName: string): Promise<boolean> {
    const ctx: common.UIAbilityContext | undefined = Store.ctx;
    if (ctx === undefined) {
      throw new Error('应用上下文未就绪');
    }
    if (!Store.exists(srcPath)) {
      throw new Error('源文件不存在，可能已被移动或删除');
    }
    const expect: number = Store.fileSize(srcPath);
    const options: picker.DocumentSaveOptions = new picker.DocumentSaveOptions();
    options.newFileNames = [fileName];
    const documentPicker: picker.DocumentViewPicker = new picker.DocumentViewPicker(ctx);
    const uris: string[] = await documentPicker.save(options);
    if (uris.length === 0) {
      return false;
    }
    const destUri: string = uris[0];
    try {
      await Store.copyAsync(srcPath, destUri);
      const written: number = Store.fileSize(destUri);
      if (expect > 0 && written !== expect) {
        throw new Error('写入不完整（' + written.toString() + '/' + expect.toString() + ' 字节）');
      }
      Log.i('Store', 'export ok: ' + fileName + ' ' + written.toString());
      return true;
    } catch (e) {
      Store.lastErrorText = Err.text(e, '导出失败');
      Log.e('Store', 'export failed: ' + Store.lastErrorText);
      // 清掉保存面板留下的空文件，避免用户看到 0 B 的残骸
      try {
        if (Store.fileSize(destUri) === 0) {
          fs.unlinkSync(destUri);
        }
      } catch (e2) {
        Log.w('Store', 'cleanup empty export failed');
      }
      throw new Error(Store.lastErrorText);
    }
  }

  static listRepos(kind: string): string[] {
    const sub: string = kind === 'dataset' ? 'datasets' : 'models';
    const dir: string = Store.rootPath() + '/' + sub;
    const out: string[] = [];
    try {
      if (!Store.exists(dir)) {
        return out;
      }
      const names: string[] = fs.listFileSync(dir);
      for (let i = 0; i < names.length; i++) {
        if (Store.isDir(dir + '/' + names[i])) {
          out.push(names[i]);
        }
      }
    } catch (e) {
      Log.w('Store', 'listRepos failed: ' + Err.text(e, ''));
    }
    out.sort((a: string, b: string) => a < b ? -1 : (a > b ? 1 : 0));
    return out;
  }

  static listFiles(dir: string, limit: number): string[] {
    const out: string[] = [];
    try {
      if (!Store.exists(dir)) {
        return out;
      }
      const names: string[] = fs.listFileSync(dir);
      for (let i = 0; i < names.length && out.length < limit; i++) {
        out.push(names[i]);
      }
    } catch (e) {
      Log.w('Store', 'listFiles failed: ' + Err.text(e, ''));
    }
    out.sort((a: string, b: string) => a < b ? -1 : (a > b ? 1 : 0));
    return out;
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

  static totalSize(): number {
    const base: string = Store.rootPath();
    return Store.dirSize(base + '/models', 0, [20000])
      + Store.dirSize(base + '/datasets', 0, [20000]);
  }

  static deleteTree(path: string): boolean {
    try {
      if (!Store.exists(path)) {
        return true;
      }
      if (Store.isDir(path)) {
        const names: string[] = fs.listFileSync(path);
        for (let i = 0; i < names.length; i++) {
          Store.deleteTree(path + '/' + names[i]);
        }
        fs.rmdirSync(path);
      } else {
        fs.unlinkSync(path);
      }
      return true;
    } catch (e) {
      Store.lastErrorText = Err.text(e, '删除失败');
      return false;
    }
  }
}
