import { promptAction } from '@kit.ArkUI';
import { Const } from '../common/Constants';
import { Tok } from '../common/Design';
import { Err } from '../common/Err';
import { common } from '@kit.AbilityKit';
import { Fmt } from '../common/Format';
import { Log } from '../common/Logger';
import { RepoFile, RepoInfo, RepoEntry, RepoParams } from '../common/Types';
import { MsApi } from '../api/MsApi';
import { Settings } from '../service/Settings';
import { Store } from '../service/Store';
import { DlItem, DlMgr } from '../service/DownloadManager';

@Entry
@Component
struct RepoDetail {
  @State kind: string = 'model';
  @State ns: string = '';
  @State repoName: string = '';
  @State info: RepoInfo = { Name: '', Path: '', License: '', Description: '', Downloads: 0 };
  @State entries: RepoEntry[] = [];
  @State loading: boolean = false;
  @State errMsg: string = '';
  @State selected: string[] = [];
  @State crumb: string = '';
  @State allSize: number = 0;
  @State allCount: number = 0;
  @State hasMore: boolean = false;
  @State notice: string = '';
  @State busy: boolean = false;
  @State localExisting: string[] = [];
  private allFiles: RepoFile[] = [];
  private page: number = 1;
  private revision: string = 'master';

  aboutToAppear(): void {
    const raw: Object | undefined = this.getUIContext().getRouter().getParams() as Object | undefined;
    if (raw !== undefined) {
      const params: RepoParams = raw as RepoParams;
      this.kind = params.kind;
      this.ns = params.namespace;
      this.repoName = params.name;
    }
    this.revision = Settings.revision;
    const ctx: common.UIAbilityContext | undefined = AppStorage.get<common.UIAbilityContext>('appContext');
    if (ctx !== undefined) {
      Settings.load(ctx).then(() => {
        this.revision = Settings.revision;
        this.loadAll();
      }).catch((e: Error) => {
        this.errMsg = Err.text(e, '配置读取失败');
      });
    } else {
      this.loadAll();
    }
  }

  private async loadAll(): Promise<void> {
    this.loading = true;
    this.errMsg = '';
    try {
      if (this.kind === 'dataset') {
        this.info = await MsApi.datasetInfo(this.ns, this.repoName, Settings.token);
        await this.reloadDir();
      } else {
        this.info = await MsApi.modelInfo(this.ns, this.repoName, Settings.token);
        this.allFiles = await MsApi.modelFiles(this.ns, this.repoName, this.revision, Settings.token);
        this.recount();
        this.buildModelView();
      }
    } catch (e) {
      this.errMsg = Err.text(e, '加载失败');
      Log.e('RepoDetail', 'load failed: ' + this.errMsg);
    }
    this.loading = false;
  }

  private recount(): void {
    let total: number = 0;
    let count: number = 0;
    for (let i = 0; i < this.allFiles.length; i++) {
      const f: RepoFile = this.allFiles[i];
      if (f.Type === 'tree') {
        continue;
      }
      total += f.Size !== undefined ? f.Size : 0;
      count++;
    }
    this.allSize = total;
    this.allCount = count;
  }

  /** 模型：全量列表按当前目录前缀聚合出目录 + 文件 */
  private buildModelView(): void {
    const prefix: string = this.crumb.length > 0 ? this.crumb + '/' : '';
    const dirs: Map<string, number> = new Map();
    const files: RepoEntry[] = [];
    for (let i = 0; i < this.allFiles.length; i++) {
      const f: RepoFile = this.allFiles[i];
      const path: string = f.Path !== undefined ? f.Path : '';
      if (path.length === 0 || path.indexOf(prefix) !== 0) {
        continue;
      }
      const rest: string = path.substring(prefix.length);
      if (rest.length === 0) {
        continue;
      }
      const slash: number = rest.indexOf('/');
      const size: number = f.Size !== undefined ? f.Size : 0;
      if (slash >= 0) {
        const full: string = prefix + rest.substring(0, slash);
        const old: number | undefined = dirs.get(full);
        dirs.set(full, (old === undefined ? 0 : old) + size);
      } else if (f.Type !== 'tree') {
        files.push({ path: path, name: rest, isDir: false, size: size });
      }
    }
    const out: RepoEntry[] = [];
    const keys: string[] = [];
    dirs.forEach((value: number, key: string) => {
      keys.push(key);
    });
    keys.sort((a: string, b: string) => a < b ? -1 : (a > b ? 1 : 0));
    for (let i = 0; i < keys.length; i++) {
      const sz: number | undefined = dirs.get(keys[i]);
      out.push({
        path: keys[i],
        name: Fmt.shortName(keys[i]),
        isDir: true,
        size: sz === undefined ? 0 : sz
      });
    }
    files.sort((a: RepoEntry, b: RepoEntry) => a.name < b.name ? -1 : (a.name > b.name ? 1 : 0));
    this.entries = out.concat(files);
    this.hasMore = false;
    this.markLocal();
  }

  private async reloadDir(): Promise<void> {
    this.page = 1;
    const data = await MsApi.datasetTree(this.ns, this.repoName, this.revision, this.crumb, 1,
      Const.PAGE_SIZE, Settings.token);
    const files: RepoFile[] = data.Files === undefined ? [] : data.Files;
    this.entries = this.toEntries(files);
    const total: number = data.TotalCount === undefined ? files.length : data.TotalCount;
    this.hasMore = this.entries.length < total;
    this.markLocal();
  }

  private async loadMore(): Promise<void> {
    if (this.kind !== 'dataset' || !this.hasMore || this.busy) {
      return;
    }
    this.busy = true;
    try {
      this.page++;
      const data = await MsApi.datasetTree(this.ns, this.repoName, this.revision, this.crumb, this.page,
        Const.PAGE_SIZE, Settings.token);
      const files: RepoFile[] = data.Files === undefined ? [] : data.Files;
      const more: RepoEntry[] = this.toEntries(files);
      this.entries = this.entries.concat(more);
      const total: number = data.TotalCount === undefined ? this.entries.length : data.TotalCount;
      this.hasMore = this.entries.length < total;
      this.markLocal();
    } catch (e) {
      this.errMsg = Err.text(e, '加载更多失败');
    }
    this.busy = false;
  }

  private toEntries(files: RepoFile[]): RepoEntry[] {
    const out: RepoEntry[] = [];
    for (let i = 0; i < files.length; i++) {
      const f: RepoFile = files[i];
      const path: string = f.Path !== undefined ? f.Path : '';
      if (path.length === 0) {
        continue;
      }
      const name: string = f.Name !== undefined ? f.Name : Fmt.shortName(path);
      out.push({
        path: path,
        name: name,
        isDir: f.Type === 'tree',
        size: f.Size !== undefined ? f.Size : 0
      });
    }
    out.sort((a: RepoEntry, b: RepoEntry) => {
      if (a.isDir !== b.isDir) {
        return a.isDir ? -1 : 1;
      }
      return a.name < b.name ? -1 : (a.name > b.name ? 1 : 0);
    });
    return out;
  }

  private markLocal(): void {
    const flags: string[] = [];
    for (let i = 0; i < this.entries.length; i++) {
      const e: RepoEntry = this.entries[i];
      if (e.isDir) {
        continue;
      }
      if (Store.exists(Store.targetPath(this.kind, this.ns, this.repoName, e.path))) {
        flags.push(e.path);
      }
    }
    this.localExisting = flags;
  }

  private enterDir(entry: RepoEntry): void {
    this.crumb = entry.path;
    this.selected = [];
    if (this.kind === 'dataset') {
      this.loading = true;
      this.reloadDir().then(() => {
        this.loading = false;
      }).catch((err: Error) => {
        this.loading = false;
        this.errMsg = Err.text(err, '目录读取失败');
      });
    } else {
      this.buildModelView();
    }
  }

  private goUp(): void {
    if (this.crumb.length === 0) {
      this.getUIContext().getRouter().back();
      return;
    }
    const idx: number = this.crumb.lastIndexOf('/');
    this.crumb = idx > 0 ? this.crumb.substring(0, idx) : '';
    this.selected = [];
    if (this.kind === 'dataset') {
      this.reloadDir().catch((err: Error) => {
        this.errMsg = Err.text(err, '目录读取失败');
      });
    } else {
      this.buildModelView();
    }
  }

  private toggle(path: string): void {
    if (this.selected.indexOf(path) >= 0) {
      this.selected = this.selected.filter((p: string) => p !== path);
    } else {
      this.selected = this.selected.concat([path]);
    }
  }

  private enqueue(path: string, size: number): void {
    const url: string = this.kind === 'dataset'
      ? MsApi.datasetDownloadUrl(this.ns, this.repoName, this.revision, path)
      : MsApi.modelDownloadUrl(this.ns, this.repoName, this.revision, path);
    const savePath: string = Store.targetPath(this.kind, this.ns, this.repoName, path);
    DlMgr.add(DlItem.make(this.kind, this.ns, this.repoName, this.revision, path, size, url, savePath));
  }

  private downloadSelected(): void {
    if (this.selected.length === 0) {
      this.notice = '请先勾选文件';
      return;
    }
    for (let i = 0; i < this.entries.length; i++) {
      const e: RepoEntry = this.entries[i];
      if (!e.isDir && this.selected.indexOf(e.path) >= 0) {
        this.enqueue(e.path, e.size);
      }
    }
    this.notice = '已加入下载队列：' + this.selected.length.toString() + ' 个文件，可在「下载」页查看进度';
    this.selected = [];
  }

  private confirmAll(): void {
    const sizeText: string = this.allSize > 0 ? Fmt.size(this.allSize) : '未知';
    this.getUIContext().getPromptAction().showDialog({
      title: '下载整个仓库',
      message: '共 ' + this.allCount.toString() + ' 个文件，合计约 ' + sizeText + '。\n加入队列后按并发数依次下载，是否继续？',
      buttons: [
        { text: '取消', color: '#8A8F9C' },
        { text: '开始下载', color: '#624AFF' }
      ]
    }).then((res: promptAction.ShowDialogSuccessResponse) => {
      if (res.index === 1) {
        this.downloadAll();
      }
    }).catch((err: Error) => {
      Log.e('RepoDetail', 'dialog error ' + err.message);
    });
  }

  private async downloadAll(): Promise<void> {
    if (this.busy) {
      return;
    }
    this.busy = true;
    this.notice = '正在收集文件…';
    try {
      if (this.kind === 'model') {
        for (let i = 0; i < this.allFiles.length; i++) {
          const f: RepoFile = this.allFiles[i];
          if (f.Type === 'tree') {
            continue;
          }
          const p: string = f.Path !== undefined ? f.Path : '';
          if (p.length === 0) {
            continue;
          }
          this.enqueue(p, f.Size !== undefined ? f.Size : 0);
        }
        this.notice = '已加入下载队列：' + this.allCount.toString() + ' 个文件';
      } else {
        const list: RepoFile[] = [];
        await this.collect('', list, 0);
        for (let i = 0; i < list.length; i++) {
          const f: RepoFile = list[i];
          const p: string = f.Path !== undefined ? f.Path : '';
          if (p.length === 0) {
            continue;
          }
          this.enqueue(p, f.Size !== undefined ? f.Size : 0);
        }
        this.allSize = 0;
        this.allCount = list.length;
        for (let i = 0; i < list.length; i++) {
          this.allSize += list[i].Size !== undefined ? (list[i].Size as number) : 0;
        }
        this.notice = '已加入下载队列：' + list.length.toString() + ' 个文件';
      }
    } catch (e) {
      this.notice = '收集文件失败：' + Err.text(e, '');
    }
    this.busy = false;
  }

  /** 数据集：递归遍历所有子目录 */
  private async collect(root: string, out: RepoFile[], depth: number): Promise<void> {
    if (depth > 10 || out.length >= Const.MAX_RECURSIVE_FILES) {
      return;
    }
    let page: number = 1;
    while (true) {
      const data = await MsApi.datasetTree(this.ns, this.repoName, this.revision, root, page,
        Const.PAGE_SIZE, Settings.token);
      const files: RepoFile[] = data.Files === undefined ? [] : data.Files;
      for (let i = 0; i < files.length; i++) {
        const f: RepoFile = files[i];
        if (f.Type === 'tree') {
          const p: string = f.Path !== undefined ? f.Path : '';
          if (p.length > 0) {
            await this.collect(p, out, depth + 1);
          }
        } else {
          out.push(f);
        }
      }
      if (files.length < Const.PAGE_SIZE || out.length >= Const.MAX_RECURSIVE_FILES) {
        break;
      }
      page++;
    }
  }

  build() {
    Column() {
      // 顶栏
      Row() {
        Text('←')
          .fontSize(18)
          .fontColor(Tok.text)
          .width(36)
          .height(36)
          .textAlign(TextAlign.Center)
          .backgroundColor(Tok.card)
          .borderRadius(12)
          .onClick(() => {
            this.goUp();
          })
        Blank()
        Text(this.kind === 'dataset' ? 'DATASET' : 'MODEL')
          .fontSize(9)
          .letterSpacing(1.5)
          .fontColor(Tok.muted)
        Text(' · ' + this.ns)
          .fontSize(9)
          .fontColor(Tok.muted)
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)
      .padding({ left: 16, right: 16, top: 6, bottom: 6 })

      // 仓库信息卡
      Column() {
        Text(this.repoName)
          .fontSize(21)
          .fontWeight(FontWeight.Bold)
          .fontColor(Tok.text)
          .maxLines(2)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        Text(this.info.ChineseName !== undefined && this.info.ChineseName.length > 0
          ? this.info.ChineseName : this.ns + '/' + this.repoName)
          .fontSize(11)
          .fontColor(Tok.primary)
          .margin({ top: 4 })
        Text(this.info.Description !== undefined && this.info.Description.length > 0
          ? this.info.Description : '暂无描述')
          .fontSize(11)
          .fontColor(Tok.sub)
          .lineHeight(17)
          .maxLines(3)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .margin({ top: 8 })

        Row() {
          this.metric(this.allCount.toString(), '文件')
          this.metric(this.allSize > 0 ? Fmt.size(this.allSize) : '—', '合计')
          this.metric(this.info.License !== undefined && this.info.License.length > 0
            ? this.info.License : '未声明', '许可')
        }
        .width('100%')
        .margin({ top: 14 })
      }
      .alignItems(HorizontalAlign.Start)
      .width('calc(100% - 32vp)')
      .padding(16)
      .linearGradient({ angle: 160, colors: [['#F7F4FF', 0.0], ['#FFFFFF', 1.0]] })
      .borderRadius(Tok.rCard)
      .margin({ left: 16, right: 16, top: 2 })

      // 目录面包屑
      Row() {
        Text(this.crumb.length === 0 ? '/' : '/' + this.crumb)
          .fontSize(11)
          .fontColor(Tok.sub)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .layoutWeight(1)
        if (this.crumb.length > 0) {
          Text('返回上级')
            .fontSize(11)
            .fontColor(Tok.primary)
            .padding({ left: 8, right: 2, top: 4, bottom: 4 })
            .onClick(() => {
              this.goUp();
            })
        }
      }
      .width('100%')
      .padding({ left: 20, right: 20, top: 14, bottom: 6 })

      if (this.notice.length > 0) {
        Text(this.notice)
          .fontSize(10)
          .fontColor('#8A5A00')
          .backgroundColor(Tok.warnSoft)
          .borderRadius(10)
          .padding(9)
          .width('calc(100% - 32vp)')
          .margin({ left: 16, right: 16, bottom: 6 })
      }

      if (this.errMsg.length > 0) {
        Text(this.errMsg)
          .fontSize(11)
          .fontColor(Tok.err)
          .backgroundColor(Tok.errSoft)
          .borderRadius(10)
          .padding(10)
          .width('calc(100% - 32vp)')
          .margin({ left: 16, right: 16, bottom: 6 })
      }

      if (this.loading) {
        Column() {
          LoadingProgress().width(24).height(24).color(Tok.primary)
          Text('正在读取仓库…')
            .fontSize(11)
            .fontColor(Tok.muted)
            .margin({ top: 10 })
        }
        .width('100%')
        .padding({ top: 50 })
        .layoutWeight(1)
      } else if (this.entries.length === 0) {
        Column() {
          Stack() {
            Column().width(88).height(88).backgroundColor(Tok.primarySoft).borderRadius(44)
            Column().width(52).height(52).backgroundColor('#DCD5FF').borderRadius(26)
            Column().width(16).height(16).backgroundColor(Tok.primary).borderRadius(8)
          }
          Text('这个目录是空的').fontSize(13).fontColor(Tok.text).margin({ top: 16 })
          Text('回到上级，或换个分支版本再试').fontSize(10).fontColor(Tok.muted).margin({ top: 6 })
        }
        .width('100%')
        .padding({ top: 40 })
        .layoutWeight(1)
      } else {
        List({ space: 8 }) {
          ForEach(this.entries, (entry: RepoEntry) => {
            ListItem() {
              this.fileRow(entry)
            }
          }, (entry: RepoEntry) => entry.path)
          if (this.hasMore) {
            ListItem() {
              Row() {
                LoadingProgress().width(16).height(16).color(Tok.primary)
                Text('加载更多')
                  .fontSize(11)
                  .fontColor(Tok.sub)
                  .margin({ left: 8 })
              }
              .width('100%')
              .justifyContent(FlexAlign.Center)
              .padding(14)
              .onClick(() => {
                this.loadMore();
              })
            }
          }
        }
        .layoutWeight(1)
        .width('100%')
        .padding({ left: 16, right: 16 })
        .scrollBar(BarState.Off)
        .edgeEffect(EdgeEffect.Spring)
      }

      // 底部操作条
      Row() {
        Column() {
          Text('已选 ' + this.selected.length.toString() + ' 项')
            .fontSize(12)
            .fontWeight(FontWeight.Medium)
            .fontColor(Tok.text)
          Text('共 ' + this.allCount.toString() + ' 个文件')
            .fontSize(9)
            .fontColor(Tok.muted)
            .margin({ top: 2 })
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)

        Button('下载选中')
          .height(40)
          .fontSize(12)
          .fontWeight(FontWeight.Medium)
          .backgroundColor(this.selected.length > 0 ? Tok.primary : '#D8DAE3')
          .fontColor('#FFFFFF')
          .borderRadius(12)
          .enabled(this.selected.length > 0)
          .onClick(() => {
            this.downloadSelected();
          })
        Button('全部下载')
          .height(40)
          .fontSize(12)
          .backgroundColor(Tok.primarySoft)
          .fontColor(Tok.primary)
          .borderRadius(12)
          .margin({ left: 8 })
          .onClick(() => {
            this.confirmAll();
          })
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)
      .padding({ left: 16, right: 16, top: 10, bottom: 10 })
      .backgroundColor(Tok.card)
      .borderRadius({ topLeft: 22, topRight: 22 })
      .shadow({ radius: 24, color: '#0B122018', offsetX: 0, offsetY: -4 })
    }
    .width('100%')
    .height('100%')
    .backgroundColor(Tok.bg)
  }

  @Builder
  metric(value: string, label: string) {
    Column() {
      Text(value)
        .fontSize(12)
        .fontWeight(FontWeight.Medium)
        .fontColor(Tok.text)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
      Text(label)
        .fontSize(9)
        .fontColor(Tok.muted)
        .margin({ top: 2 })
    }
    .alignItems(HorizontalAlign.Start)
    .layoutWeight(1)
  }

  @Builder
  fileRow(entry: RepoEntry) {
    Row() {
      Text(entry.isDir ? 'DIR' : Fmt.ext(entry.path))
        .fontSize(9)
        .fontWeight(FontWeight.Medium)
        .fontColor(entry.isDir ? Tok.primary : Tok.sub)
        .width(36)
        .height(36)
        .textAlign(TextAlign.Center)
        .backgroundColor(entry.isDir ? Tok.primarySoft : Tok.chip)
        .borderRadius(10)

      Column() {
        Row() {
          Text(entry.name)
            .fontSize(13)
            .fontColor(Tok.text)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .layoutWeight(1)
          if (this.localExisting.indexOf(entry.path) >= 0) {
            Text('已存在')
              .fontSize(9)
              .fontColor(Tok.ok)
              .backgroundColor(Tok.okSoft)
              .borderRadius(6)
              .padding({ left: 6, right: 6, top: 2, bottom: 2 })
              .margin({ left: 6 })
          }
        }
        .width('100%')

        Text(entry.isDir ? '文件夹' : Fmt.size(entry.size))
          .fontSize(10)
          .fontColor(Tok.muted)
          .margin({ top: 3 })
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)
      .margin({ left: 10 })
      .onClick(() => {
        if (!entry.isDir) {
          this.toggle(entry.path);
        }
      })

      if (entry.isDir) {
        Text('›')
          .fontSize(16)
          .fontColor(Tok.muted)
          .width(20)
          .textAlign(TextAlign.Center)
      } else {
        Checkbox({ name: entry.path, group: 'files' })
          .select(this.selected.indexOf(entry.path) >= 0)
          .selectedColor(Tok.primary)
          .width(18)
          .height(18)
          .onChange(() => {
            this.toggle(entry.path);
          })
        Text('下载')
          .fontSize(10)
          .fontColor(Tok.primary)
          .padding({ left: 8, right: 8, top: 5, bottom: 5 })
          .backgroundColor(Tok.primarySoft)
          .borderRadius(8)
          .margin({ left: 8 })
          .onClick(() => {
            this.enqueue(entry.path, entry.size);
            this.notice = '已加入队列：' + entry.name;
          })
      }
    }
    .alignItems(VerticalAlign.Center)
    .padding(12)
    .width('100%')
    .backgroundColor(Tok.card)
    .borderRadius(16)
    .onClick(() => {
      if (entry.isDir) {
        this.enterDir(entry);
      }
    })
  }
}
