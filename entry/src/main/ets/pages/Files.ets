import { Tok } from '../common/Design';
import { Fmt } from '../common/Format';
import { Err } from '../common/Err';
import { Store } from '../service/Store';

/**
 * 应用内文件浏览：即使下载到私有目录，也能在这里查看、导出、删除
 */
@Entry
@Component
struct Files {
  @State path: string = '';
  @State items: string[] = [];
  @State tip: string = '';
  @State exporting: string = '';
  @State rootLabel: string = '';
  private root: string = '';

  aboutToAppear(): void {
    this.root = Store.rootPath();
    this.rootLabel = Store.rootLabel();
    this.reload();
  }

  private currentDir(): string {
    return this.path.length > 0 ? this.root + '/' + this.path : this.root;
  }

  private reload(): void {
    this.items = Store.listFiles(this.currentDir(), 500);
  }

  private goUp(): void {
    if (this.path.length === 0) {
      this.getUIContext().getRouter().back();
      return;
    }
    const idx: number = this.path.lastIndexOf('/');
    this.path = idx > 0 ? this.path.substring(0, idx) : '';
    this.reload();
  }

  private enter(name: string): void {
    this.path = this.path.length > 0 ? this.path + '/' + name : name;
    this.reload();
  }

  private async exportItem(name: string): Promise<void> {
    if (this.exporting.length > 0) {
      return;
    }
    const full: string = this.currentDir() + '/' + name;
    const size: number = Store.fileSize(full);
    this.exporting = name;
    this.tip = '正在导出 ' + name + '（' + Fmt.size(size) + '），大文件请耐心等待…';
    try {
      const ok: boolean = await Store.exportFile(full, name);
      this.tip = ok ? '已导出 ' + name + '（' + Fmt.size(size) + '）' : '已取消导出';
    } catch (e) {
      this.tip = '导出失败：' + Err.text(e, '未知错误');
    }
    this.exporting = '';
  }

  private deleteItem(name: string): void {
    const full: string = this.currentDir() + '/' + name;
    if (Store.deleteTree(full)) {
      this.tip = '已删除：' + name;
      this.reload();
    } else {
      this.tip = '删除失败：' + Store.lastError();
    }
  }

  build() {
    Column() {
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
        Column() {
          Text('已下载文件')
            .fontSize(15)
            .fontWeight(FontWeight.Medium)
            .fontColor(Tok.text)
          Text(this.rootLabel + ' · /' + this.path)
            .fontSize(10)
            .fontColor(Tok.muted)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .margin({ top: 2 })
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)
        .margin({ left: 8 })
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)
      .padding({ left: 12, right: 16, top: 6, bottom: 8 })

      if (this.tip.length > 0) {
        Text(this.tip)
          .fontSize(10)
          .fontColor('#8A5A00')
          .backgroundColor(Tok.warnSoft)
          .borderRadius(10)
          .padding(9)
          .width('calc(100% - 32vp)')
          .margin({ left: 16, right: 16, bottom: 8 })
      }

      if (this.items.length === 0) {
        Column() {
          Stack() {
            Column().width(88).height(88).backgroundColor(Tok.primarySoft).borderRadius(44)
            Column().width(52).height(52).backgroundColor('#DCD5FF').borderRadius(26)
            Column().width(16).height(16).backgroundColor(Tok.primary).borderRadius(8)
          }
          Text('这个目录还没有文件').fontSize(13).fontColor(Tok.text).margin({ top: 16 })
          Text('回到模型详情页下载一些文件吧').fontSize(10).fontColor(Tok.muted).margin({ top: 6 })
        }
        .width('100%')
        .padding({ top: 40 })
        .layoutWeight(1)
      } else {
        List({ space: 8 }) {
          ForEach(this.items, (name: string) => {
            ListItem() {
              this.row(name)
            }
          }, (name: string) => name)
        }
        .layoutWeight(1)
        .width('100%')
        .padding({ left: 16, right: 16 })
        .scrollBar(BarState.Off)
        .edgeEffect(EdgeEffect.Spring)
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(Tok.bg)
  }

  @Builder
  row(name: string) {
    Row() {
      Text(Store.isDir(this.currentDir() + '/' + name) ? 'DIR' : Fmt.ext(name))
        .fontSize(9)
        .fontWeight(FontWeight.Medium)
        .fontColor(Store.isDir(this.currentDir() + '/' + name) ? Tok.primary : Tok.sub)
        .width(36)
        .height(36)
        .textAlign(TextAlign.Center)
        .backgroundColor(Store.isDir(this.currentDir() + '/' + name) ? Tok.primarySoft : Tok.chip)
        .borderRadius(10)

      Column() {
        Text(name)
          .fontSize(13)
          .fontColor(Tok.text)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .width('100%')
        Text(Store.isDir(this.currentDir() + '/' + name) ? '文件夹'
          : Fmt.size(Store.fileSize(this.currentDir() + '/' + name)))
          .fontSize(10)
          .fontColor(Tok.muted)
          .margin({ top: 3 })
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)
      .margin({ left: 10 })

      if (!Store.isDir(this.currentDir() + '/' + name)) {
        Text(this.exporting === name ? '导出中' : '导出')
          .fontSize(10)
          .fontColor(this.exporting.length > 0 ? Tok.muted : Tok.primary)
          .padding({ left: 8, right: 8, top: 5, bottom: 5 })
          .backgroundColor(this.exporting.length > 0 ? Tok.chip : Tok.primarySoft)
          .borderRadius(8)
          .onClick(() => {
            this.exportItem(name);
          })
      }
      Text('删除')
        .fontSize(10)
        .fontColor(Tok.muted)
        .padding({ left: 8, right: 8, top: 5, bottom: 5 })
        .backgroundColor(Tok.chip)
        .borderRadius(8)
        .margin({ left: 6 })
        .onClick(() => {
          this.deleteItem(name);
        })
    }
    .alignItems(VerticalAlign.Center)
    .padding(12)
    .width('100%')
    .backgroundColor(Tok.card)
    .borderRadius(16)
    .onClick(() => {
      if (Store.isDir(this.currentDir() + '/' + name)) {
        this.enter(name);
      }
    })
  }
}
