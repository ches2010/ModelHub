import { request } from '@kit.BasicServicesKit';
import { preferences } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';
import { Const } from '../common/Constants';
import { Log } from '../common/Logger';
import { Fmt } from '../common/Format';
import { Store } from './Store';
import { Err } from '../common/Err';
import { AuthHeader } from '../common/AuthHeader';
import { TaskRecord } from '../common/Types';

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

  toRecord(): TaskRecord {
    return {
      id: this.id,
      kind: this.kind,
      namespace: this.namespace,
      repoName: this.repoName,
      revision: this.revision,
      filePath: this.filePath,
      url: this.url,
      savePath: this.savePath,
      size: this.size,
      received: this.received,
      state: this.state,
      error: this.error
    };
  }

  static fromRecord(r: TaskRecord): DlItem {
    const item: DlItem = new DlItem();
    item.id = r.id;
    item.kind = r.kind;
    item.namespace = r.namespace;
    item.repoName = r.repoName;
    item.revision = r.revision;
    item.filePath = r.filePath;
    item.url = r.url;
    item.savePath = r.savePath;
    item.size = r.size;
    item.received = r.received;
    item.state = r.state;
    item.error = r.error;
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
  private static prefs: preferences.Preferences | undefined = undefined;
  private static loadingPrefs: Promise<preferences.Preferences | undefined> | undefined = undefined;
  private static verifyTimer: number = -1;
  static maxConcurrent: number = 2;

  static init(ctx: common.UIAbilityContext): void {
    DlMgr.ctx = ctx;
    DlMgr.restore().catch((e: Error) => {
      Log.w('DlMgr', 'restore failed: ' + Err.text(e, ''));
    });
  }

  private static prefsAsync(): Promise<preferences.Preferences | undefined> {
    if (DlMgr.prefs !== undefined) {
      return Promise.resolve(DlMgr.prefs);
    }
    if (DlMgr.loadingPrefs !== undefined) {
      return DlMgr.loadingPrefs;
    }
    const ctx: common.UIAbilityContext | undefined = DlMgr.ctx;
    if (ctx === undefined) {
      return Promise.resolve(undefined);
    }
    DlMgr.loadingPrefs = preferences.getPreferences(ctx, 'modelhub_tasks')
      .then((p: preferences.Preferences) => {
        DlMgr.prefs = p;
        return p;
      })
      .catch((e: Error) => {
        Log.w('DlMgr', 'task prefs failed');
        return undefined;
      });
    return DlMgr.loadingPrefs;
  }

  /** 落盘任务列表，重启后可恢复，避免「通知栏还在跑、列表却空了」 */
  private static persist(): void {
    const recs: TaskRecord[] = [];
    for (let i = 0; i < DlMgr.items.length; i++) {
      recs.push(DlMgr.items[i].toRecord());
    }
    const json: string = JSON.stringify(recs);
    DlMgr.prefsAsync().then((p: preferences.Preferences | undefined) => {
      if (p === undefined) {
        return;
      }
      p.put('tasks', json).then(() => p.flush()).catch((e: Error) => {
        Log.w('DlMgr', 'persist failed');
      });
    });
  }

  /**
   * 重启后系统下载服务可能仍在后台跑，
   * 每 5s 检查一次中断任务的目标文件，写满即转为完成（最多盯 2 分钟）。
   */
  private static startVerify(): void {
    if (DlMgr.verifyTimer >= 0) {
      return;
    }
    let rounds: number = 0;
    DlMgr.verifyTimer = setInterval(() => {
      rounds++;
      let changed: boolean = false;
      for (let i = 0; i < DlMgr.items.length; i++) {
        const item: DlItem = DlMgr.items[i];
        if (item.state !== 'interrupted' || item.size <= 0) {
          continue;
        }
        const size: number = Store.fileSize(item.savePath);
        if (size === item.size) {
          item.state = 'done';
          item.received = size;
          item.error = '';
          changed = true;
        } else if (size > 0 && size !== item.received) {
          item.received = size;
          changed = true;
        }
      }
      if (changed) {
        DlMgr.persist();
      }
      if (rounds >= 24 || !DlMgr.hasInterrupted()) {
        if (DlMgr.verifyTimer >= 0) {
          clearInterval(DlMgr.verifyTimer);
          DlMgr.verifyTimer = -1;
        }
      }
    }, 5000);
  }

  private static hasInterrupted(): boolean {
    for (let i = 0; i < DlMgr.items.length; i++) {
      if (DlMgr.items[i].state === 'interrupted') {
        return true;
      }
    }
    return false;
  }

  static async restore(): Promise<void> {
    const p: preferences.Preferences | undefined = await DlMgr.prefsAsync();
    if (p === undefined) {
      return;
    }
    let raw: string = '';
    try {
      const v: preferences.ValueType = p.getSync('tasks', '');
      if (typeof v === 'string') {
        raw = v as string;
      }
    } catch (e) {
      return;
    }
    if (raw.length === 0) {
      return;
    }
    try {
      const recs: TaskRecord[] = JSON.parse(raw) as TaskRecord[];
      const out: DlItem[] = [];
      for (let i = 0; i < recs.length; i++) {
        const item: DlItem = DlItem.fromRecord(recs[i]);
        if (item.state === 'running' || item.state === 'waiting' || item.state === 'paused') {
          // 进程重启后系统任务句柄不可恢复：文件已完整就当作完成，否则标记中断
          if (item.size > 0 && Store.exists(item.savePath) && Store.fileSize(item.savePath) === item.size) {
            item.state = 'done';
            item.received = item.size;
            item.error = '';
          } else {
            item.state = 'interrupted';
            item.error = '应用重启后任务已中断，可点「重试」重新下载';
          }
        }
        out.push(item);
      }
      DlMgr.items = out;
      Store.clearPending();
      DlMgr.persist();
      DlMgr.startVerify();
      Log.i('DlMgr', 'restored ' + out.length.toString() + ' tasks');
    } catch (e) {
      Log.w('DlMgr', 'restore parse failed');
    }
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
      DlMgr.persist();
      return;
    }
    DlMgr.items.push(item);
    DlMgr.queue.push(item.id);
    DlMgr.persist();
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
              item.error = '文件已下载完成，但保存到所选目录失败：' + Store.lastError();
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
    DlMgr.persist();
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
    DlMgr.persist();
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
        DlMgr.persist();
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
    DlMgr.persist();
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
    DlMgr.persist();
    DlMgr.pump();
  }

  static clearFinished(): void {
    DlMgr.items = DlMgr.items.filter((it: DlItem) => it.state !== 'done' && it.state !== 'failed');
    DlMgr.persist();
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
