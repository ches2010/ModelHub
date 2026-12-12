import { Tok } from '../common/Design';
import { Fmt } from '../common/Format';
import { DlItem, DlMgr } from '../service/DownloadManager';
import { Settings } from '../service/Settings';

@Component
export struct DownloadsTab {
  @State items: DlItem[] = [];
  @State speed: number = 0;
  @State totalBytes: number = 0;
  @State receivedBytes: number = 0;
  @State doneCount: number = 0;
  @State runCount: number = 0;
  private timer: number = -1;
  private lastBytes: number = 0;
  private lastTime: number = 0;

  aboutToAppear(): void {
    DlMgr.maxConcurrent = Settings.concurrency;
    this.refresh();
    this.timer = setInterval(() => {
      this.refresh();
    }, 700);
  }

  aboutToDisappear(): void {
    if (this.timer >= 0) {
      clearInterval(this.timer);
      this.timer = -1;
    }
  }

  private refresh(): void {
    this.items = DlMgr.snapshot();
    let done: number = 0;
    let total: number = 0;
    let received: number = 0;
    for (let i = 0; i < this.items.length; i++) {
      const it: DlItem = this.items[i];
      if (it.state === 'done') {
        done++;
      }
      total += it.size;
      received += it.received;
    }
    this.doneCount = done;
    this.totalBytes = total;
    this.receivedBytes = received;
    this.runCount = DlMgr.pendingCount();
    const now: number = Date.now();
    if (this.lastTime > 0) {
      const dt: number = (now - this.lastTime) / 1000;
      if (dt >= 0.5) {
        const delta: number = received - this.lastBytes;
        this.speed = delta > 0 ? Math.round(delta / dt) : 0;
        this.lastBytes = received;
        this.lastTime = now;
      }
    } else {
      this.lastBytes = received;
      this.lastTime = now;
    }
  }

  private stateText(state: string): string {
    if (state === 'done') {
      return '已完成';
    }
    if (state === 'running') {
      return '下载中';
    }
    if (state === 'paused') {
      return '已暂停';
    }
    if (state === 'failed') {
      return '失败';
    }
    return '排队中';
  }

  private stateColor(state: string): string {
    if (state === 'done') {
      return Tok.ok;
    }
    if (state === 'failed') {
      return Tok.err;
    }
    if (state === 'running') {
      return Tok.primary;
    }
    return Tok.muted;
  }

  private stateBg(state: string): string {
    if (state === 'done') {
      return Tok.okSoft;
    }
    if (state === 'failed') {
      return Tok.errSoft;
    }
    if (state === 'running') {
      return Tok.primarySoft;
    }
    return Tok.chip;
  }

  build() {
    Column() {
      Column() {
        Text('TRANSFERS')
          .fontSize(10)
          .letterSpacing(2)
          .fontColor(Tok.muted)
        Row() {
          Text('下载')
            .fontSize(26)
            .fontWeight(FontWeight.Bold)
            .fontColor(Tok.text)
            .layoutWeight(1)
          if (this.runCount > 0) {
            Text('全部暂停')
              .fontSize(11)
              .fontColor(Tok.sub)
              .padding({ left: 10, right: 10, top: 6, bottom: 6 })
              .backgroundColor(Tok.card)
              .borderRadius(10)
              .onClick(() => {
                DlMgr.pauseAll();
              })
          }
        }
        .width('100%')
        .margin({ top: 4 })
        Text('由系统下载服务承载，支持断点续传')
          .fontSize(11)
          .fontColor(Tok.sub)
          .margin({ top: 2 })
      }
      .alignItems(HorizontalAlign.Start)
      .width('100%')
      .padding({ left: 20, right: 20, top: 16, bottom: 12 })

      // 汇总卡
      Column() {
        Row() {
          this.stat(Fmt.size(this.totalBytes), '总量')
          Column().width(1).height(26).backgroundColor(Tok.line)
          this.stat(this.items.length.toString(), '任务')
          Column().width(1).height(26).backgroundColor(Tok.line)
          this.stat(this.doneCount.toString(), '完成')
          Column().width(1).height(26).backgroundColor(Tok.line)
          this.stat(Fmt.speed(this.speed), '速度')
        }
        .width('100%')
        .alignItems(VerticalAlign.Center)

        Progress({
          value: this.receivedBytes,
          total: this.totalBytes > 0 ? this.totalBytes : 1,
          type: ProgressType.Linear
        })
          .width('100%')
          .height(4)
          .color(Tok.primary)
          .backgroundColor('#EDEBFF')
          .margin({ top: 14 })

        Row() {
          Text('总进度 ' + Fmt.percent(this.receivedBytes, this.totalBytes).toFixed(0) + '%')
            .fontSize(10)
            .fontColor(Tok.muted)
          Blank()
          Text(Fmt.size(this.receivedBytes) + ' / ' + Fmt.size(this.totalBytes))
            .fontSize(10)
            .fontColor(Tok.muted)
        }
        .width('100%')
        .margin({ top: 8 })
      }
      .width('calc(100% - 32vp)')
      .padding(16)
      .backgroundColor(Tok.card)
      .borderRadius(Tok.rCard)
      .margin({ left: 16, right: 16 })

      if (this.items.length === 0) {
        Column() {
          Stack() {
            Column().width(104).height(104).backgroundColor(Tok.primarySoft).borderRadius(52)
            Column().width(64).height(64).backgroundColor('#DCD5FF').borderRadius(32)
            Column().width(22).height(3).backgroundColor(Tok.primary).borderRadius(2)
          }
          Text('还没有下载任务').fontSize(14).fontColor(Tok.text).margin({ top: 18 })
          Text('在模型或数据集详情页选择文件即可开始')
            .fontSize(11)
            .fontColor(Tok.muted)
            .margin({ top: 6 })
        }
        .width('100%')
        .padding({ top: 44 })
        .layoutWeight(1)
      } else {
        List({ space: 10 }) {
          ForEach(this.items, (item: DlItem) => {
            ListItem() {
              this.row(item)
            }
          }, (item: DlItem) => item.id + '|' + item.state + '|' + Math.floor(item.received / 4096).toString())
        }
        .layoutWeight(1)
        .width('100%')
        .padding({ left: 16, right: 16, top: 10 })
        .scrollBar(BarState.Off)
      }

      if (this.items.length > 0) {
        Row() {
          Text('清理记录不会删除已下载文件')
            .fontSize(10)
            .fontColor(Tok.muted)
            .layoutWeight(1)
          Text('清空已完成/失败')
            .fontSize(11)
            .fontColor(Tok.sub)
            .padding({ left: 10, right: 10, top: 6, bottom: 6 })
            .backgroundColor(Tok.card)
            .borderRadius(10)
            .onClick(() => {
              DlMgr.clearFinished();
              this.refresh();
            })
        }
        .width('100%')
        .padding({ left: 20, right: 20, top: 8, bottom: 6 })
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(Tok.bg)
  }

  @Builder
  stat(value: string, label: string) {
    Column() {
      Text(value)
        .fontSize(13)
        .fontWeight(FontWeight.Medium)
        .fontColor(Tok.text)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
      Text(label)
        .fontSize(9)
        .fontColor(Tok.muted)
        .margin({ top: 3 })
    }
    .layoutWeight(1)
  }

  @Builder
  row(item: DlItem) {
    Column() {
      Row() {
        Text(Fmt.ext(item.filePath))
          .fontSize(9)
          .fontWeight(FontWeight.Medium)
          .fontColor(item.kind === 'dataset' ? Tok.accent : Tok.primary)
          .width(36)
          .height(36)
          .textAlign(TextAlign.Center)
          .backgroundColor(item.kind === 'dataset' ? Tok.accentSoft : Tok.primarySoft)
          .borderRadius(10)

        Column() {
          Text(Fmt.shortName(item.filePath))
            .fontSize(13)
            .fontWeight(FontWeight.Medium)
            .fontColor(Tok.text)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .width('100%')
          Text(item.namespace + '/' + item.repoName)
            .fontSize(10)
            .fontColor(Tok.muted)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .margin({ top: 3 })
            .width('100%')
        }
        .layoutWeight(1)
        .alignItems(HorizontalAlign.Start)
        .margin({ left: 10 })

        Text(this.stateText(item.state))
          .fontSize(9)
          .fontColor(this.stateColor(item.state))
          .backgroundColor(this.stateBg(item.state))
          .borderRadius(6)
          .padding({ left: 7, right: 7, top: 3, bottom: 3 })
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)

      Progress({
        value: item.received,
        total: item.size > 0 ? item.size : 1,
        type: ProgressType.Linear
      })
        .width('100%')
        .height(4)
        .color(this.stateColor(item.state))
        .backgroundColor('#EEF0F6')
        .margin({ top: 12 })

      Row() {
        Text(Fmt.size(item.received) + ' / ' + (item.size > 0 ? Fmt.size(item.size) : '未知'))
          .fontSize(10)
          .fontColor(Tok.muted)
        Text(' · ' + Fmt.percent(item.received, item.size).toFixed(0) + '%')
          .fontSize(10)
          .fontColor(Tok.muted)
        Blank()
        if (item.state === 'failed' && item.error.length > 0) {
          Text(item.error)
            .fontSize(9)
            .fontColor(Tok.err)
            .maxLines(1)
            .margin({ right: 8 })
        }
        if (item.state === 'running') {
          Text('暂停')
            .fontSize(10)
            .fontColor(Tok.sub)
            .padding({ left: 9, right: 9, top: 5, bottom: 5 })
            .backgroundColor(Tok.chip)
            .borderRadius(8)
            .margin({ left: 8 })
            .onClick(() => {
              DlMgr.pause(item.id);
            })
        }
        if (item.state === 'paused' || item.state === 'waiting') {
          Text('继续')
            .fontSize(10)
            .fontColor(Tok.primary)
            .padding({ left: 9, right: 9, top: 5, bottom: 5 })
            .backgroundColor(Tok.primarySoft)
            .borderRadius(8)
            .margin({ left: 8 })
            .onClick(() => {
              DlMgr.resume(item.id);
            })
        }
        if (item.state === 'failed') {
          Text('重试')
            .fontSize(10)
            .fontColor(Tok.primary)
            .padding({ left: 9, right: 9, top: 5, bottom: 5 })
            .backgroundColor(Tok.primarySoft)
            .borderRadius(8)
            .margin({ left: 8 })
            .onClick(() => {
              DlMgr.retry(item.id);
            })
        }
        Text('移除')
          .fontSize(10)
          .fontColor(Tok.muted)
          .padding({ left: 9, right: 9, top: 5, bottom: 5 })
          .backgroundColor(Tok.chip)
          .borderRadius(8)
          .margin({ left: 6 })
          .onClick(() => {
            DlMgr.remove(item.id);
            this.refresh();
          })
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)
      .margin({ top: 8 })
    }
    .padding(14)
    .width('100%')
    .backgroundColor(Tok.card)
    .borderRadius(Tok.rCard)
    .shadow({ radius: 16, color: '#0B122010', offsetX: 0, offsetY: 5 })
  }
}
