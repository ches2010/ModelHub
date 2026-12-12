import { request } from '@kit.BasicServicesKit';
import { common } from '@kit.AbilityKit';
import { Const } from '../common/Constants';
import { Log } from '../common/Logger';
import { Fmt } from '../common/Format';
import { Store } from './Store';
import { Err } from '../common/Err';
import { AuthHeader } from '../common/AuthHeader';

/**
 * 单个下载项
 */
export class DlItem {
  id: string = '';
  kind: string = 'model';
  namespace: string = '';
  repoName: string = '';
  revision: string = 'master';
  filePath: string = '';
  url: string = '';
  savePath: string = '';
  size: number = 0;
  received: number = 0;
  state: string = 'waiting';
  error: string = '';

  static make(kind: string, ns: string, repoName: string, revision: string,
    filePath: string, size: number, url: string, savePath: string): DlItem {
    const item: DlItem = new DlItem();
    item.kind = kind;
    item.namespace = ns;
    item.repoName = repoName;
    item.revision = revision;
    item.filePath = filePath;
    item.url = url;
    item.savePath = savePath;
    item.size = size;
    item.received = 0;
    item.state = 'waiting';
    item.id = kind + '|' + ns + '/' + repoName + '|' + revision + '|' + filePath;
    return item;
  }
}

/**
 * 下载队列：并发上限 + 暂停/继续/重试/删除
 * 使用系统下载服务（request.downloadFile），自带进度回调与断点续传能力。
 */
export class DlMgr {
  private static items: DlItem[] = [];
  private static queue: string[] = [];
  private static tasks: Map<string, request.DownloadTask> = new Map();
  private static running: number = 0;
  private static ctx: common.UIAbilityContext | undefined = undefined;
  static maxConcurrent: number = 2;

  static init(ctx: common.UIAbilityContext): void {
    DlMgr.ctx = ctx;
  }

  static snapshot(): DlItem[] {
    return DlMgr.items.slice();
  }

  static find(id: string): DlItem | undefined {
    for (let i = 0; i < DlMgr.items.length; i++) {
      if (DlMgr.items[i].id === id) {
        return DlMgr.items[i];
      }
    }
    return undefined;
  }

  static runningCount(): number {
    return DlMgr.running;
  }

  static pendingCount(): number {
    let n: number = 0;
    for (let i = 0; i < DlMgr.items.length; i++) {
      const s: string = DlMgr.items[i].state;
      if (s === 'running' || s === 'waiting' || s === 'paused') {
        n++;
      }
    }
    return n;
  }

  /** 入队；若文件已完整存在于沙箱则直接标记为已完成 */
  static add(item: DlItem): void {
    const exist: DlItem | undefined = DlMgr.find(item.id);
    if (exist !== undefined) {
      if (exist.state !== 'running' && exist.state !== 'waiting') {
        exist.state = 'waiting';
        exist.error = '';
        DlMgr.queue.push(exist.id);
        DlMgr.pump();
      }
      return;
    }
    const localSize: number = Store.fileSize(item.savePath);
    if (localSize > 0 && (item.size <= 0 || localSize === item.size)) {
      item.state = 'done';
      item.received = localSize;
      item.size = localSize;
      DlMgr.items.push(item);
      return;
    }
    DlMgr.items.push(item);
    DlMgr.queue.push(item.id);
    DlMgr.pump();
  }

  private static pump(): void {
    while (DlMgr.running < DlMgr.maxConcurrent && DlMgr.queue.length > 0) {
      const id: string | undefined = DlMgr.queue.shift();
      if (id === undefined) {
        break;
      }
      const item: DlItem | undefined = DlMgr.find(id);
      if (item === undefined || item.state !== 'waiting') {
        continue;
      }
      DlMgr.start(item);
    }
  }

  private static async start(item: DlItem): Promise<void> {
    const ctx: common.UIAbilityContext | undefined = DlMgr.ctx;
    if (ctx === undefined) {
      item.state = 'failed';
      item.error = '缺少应用上下文';
      return;
    }
    item.state = 'running';
    item.error = '';
    DlMgr.running++;
    // 自定义目录时，系统下载服务只能写沙箱，先落缓存再搬运
    const custom: boolean = Store.isCustom();
    const workPath: string = custom ? Store.workPath(item.id) : item.savePath;
    try {
      Store.ensureParent(workPath);
      const header: Record<string, string> = { 'User-Agent': Const.UA };
      if (AuthHeader.token.length > 0) {
        header['Authorization'] = 'Bearer ' + AuthHeader.token;
      } else if (AuthHeader.cookie.length > 0) {
        header['Cookie'] = AuthHeader.cookie;
      }
      const config: request.DownloadConfig = {
        url: item.url,
        header: header,
        filePath: workPath,
        enableMetered: true,
        enableRoaming: true,
        background: true,
        description: item.repoName + '/' + item.filePath,
        title: Fmt.shortName(item.filePath)
      };
      const task: request.DownloadTask = await request.downloadFile(ctx, config);
      DlMgr.tasks.set(item.id, task);
      task.on('progress', (received: number, total: number) => {
        item.received = received;
        if (total > 0) {
          item.size = total;
        }
      });
      task.on('complete', () => {
        if (custom) {
          // 大文件搬运不能阻塞下载回调，异步复制完成后再落状态
          Store.publishAsync(workPath, item.savePath).then((ok: boolean) => {
            if (ok) {
              item.state = 'done';
              if (item.size > 0) {
                item.received = item.size;
              }
              Log.i('DlMgr', 'complete ' + item.filePath);
            } else {
              item.state = 'failed';
              item.error = '已下载到缓存，复制到目标目录失败：' + Store.lastError();
              Log.e('DlMgr', 'publish failed ' + item.filePath);
            }
            DlMgr.finish(item);
          });
          return;
        }
        item.state = 'done';
        if (item.size > 0) {
          item.received = item.size;
        }
        Log.i('DlMgr', 'complete ' + item.filePath);
        DlMgr.finish(item);
      });
      task.on('fail', (err: number) => {
        item.state = 'failed';
        item.error = '下载失败（错误码 ' + err.toString() + '）';
        Log.e('DlMgr', 'fail ' + item.filePath + ' err=' + err.toString());
        DlMgr.finish(item);
      });
    } catch (e) {
      item.state = 'failed';
      item.error = Err.text(e, '下载启动失败');
      Log.e('DlMgr', 'start error ' + item.error);
      if (custom && Store.exists(workPath)) {
        Store.deleteTree(workPath);
      }
      DlMgr.finish(item);
    }
  }

  private static finish(item: DlItem): void {
    if (DlMgr.running > 0) {
      DlMgr.running--;
    }
    DlMgr.tasks.delete(item.id);
    DlMgr.pump();
  }

  static async pause(id: string): Promise<void> {
    const item: DlItem | undefined = DlMgr.find(id);
    if (item === undefined) {
      return;
    }
    const task: request.DownloadTask | undefined = DlMgr.tasks.get(id);
    if (task !== undefined) {
      try {
        await task.pause();
      } catch (e) {
        Log.w('DlMgr', 'pause failed ' + id);
      }
    }
    if (item.state === 'running') {
      if (DlMgr.running > 0) {
        DlMgr.running--;
      }
    }
    item.state = 'paused';
  }

  static async resume(id: string): Promise<void> {
    const item: DlItem | undefined = DlMgr.find(id);
    if (item === undefined) {
      return;
    }
    const task: request.DownloadTask | undefined = DlMgr.tasks.get(id);
    if (task !== undefined) {
      try {
        await task.resume();
        item.state = 'running';
        DlMgr.running++;
        return;
      } catch (e) {
        Log.w('DlMgr', 'resume failed, requeue ' + id);
      }
    }
    item.state = 'waiting';
    item.error = '';
    DlMgr.queue.push(item.id);
    DlMgr.pump();
  }

  static retry(id: string): void {
    const item: DlItem | undefined = DlMgr.find(id);
    if (item === undefined) {
      return;
    }
    item.state = 'waiting';
    item.error = '';
    item.received = 0;
    DlMgr.queue.push(item.id);
    DlMgr.pump();
  }

  static async remove(id: string): Promise<void> {
    const item: DlItem | undefined = DlMgr.find(id);
    const task: request.DownloadTask | undefined = DlMgr.tasks.get(id);
    if (task !== undefined) {
      try {
        await task.delete();
      } catch (e) {
        Log.w('DlMgr', 'delete task failed ' + id);
      }
      DlMgr.tasks.delete(id);
    }
    if (item !== undefined && item.state === 'running' && DlMgr.running > 0) {
      DlMgr.running--;
    }
    DlMgr.items = DlMgr.items.filter((it: DlItem) => it.id !== id);
    DlMgr.queue = DlMgr.queue.filter((qid: string) => qid !== id);
    DlMgr.pump();
  }

  static clearFinished(): void {
    DlMgr.items = DlMgr.items.filter((it: DlItem) => it.state !== 'done' && it.state !== 'failed');
  }

  static async pauseAll(): Promise<void> {
    const list: DlItem[] = DlMgr.snapshot();
    for (let i = 0; i < list.length; i++) {
      if (list[i].state === 'running' || list[i].state === 'waiting') {
        await DlMgr.pause(list[i].id);
      }
    }
  }
}
