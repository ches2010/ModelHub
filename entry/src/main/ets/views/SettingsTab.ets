import { common } from '@kit.AbilityKit';
import { Tok } from '../common/Design';
import { Fmt } from '../common/Format';
import { Err } from '../common/Err';
import { Settings } from '../service/Settings';
import { Store } from '../service/Store';
import { DlMgr } from '../service/DownloadManager';

@Component
export struct SettingsTab {
  @State token: string = '';
  @State revision: string = 'master';
  @State concurrency: number = 2;
  @State showToken: boolean = false;
  @State saved: string = '';
  @State usedSize: number = 0;
  @State dirPath: string = '';

  aboutToAppear(): void {
    this.token = Settings.token;
    this.revision = Settings.revision;
    this.concurrency = Settings.concurrency;
    this.dirPath = Store.filesDir;
    this.usedSize = Store.totalSize();
    const ctx: common.UIAbilityContext | undefined = AppStorage.get<common.UIAbilityContext>('appContext');
    if (ctx !== undefined) {
      Settings.load(ctx).then(() => {
        this.token = Settings.token;
        this.revision = Settings.revision;
        this.concurrency = Settings.concurrency;
        DlMgr.maxConcurrent = this.concurrency;
        this.usedSize = Store.totalSize();
      }).catch((e: Error) => {
        this.saved = Err.text(e, '配置读取失败');
      });
    }
  }

  private async save(): Promise<void> {
    await Settings.setToken(this.token);
    await Settings.setRevision(this.revision);
    await Settings.setConcurrency(this.concurrency);
    DlMgr.maxConcurrent = this.concurrency;
    this.saved = '已保存';
    setTimeout(() => {
      this.saved = '';
    }, 1600);
  }

  @Builder
  sectionTitle(text: string, note: string, topGap: number) {
    Row() {
      Text(text)
        .fontSize(11)
        .letterSpacing(1.2)
        .fontColor(Tok.muted)
        .layoutWeight(1)
      Text(note).fontSize(10).fontColor(Tok.muted)
    }
    .width('100%')
    .padding({ left: 4, right: 4, bottom: 8 })
    .margin({ top: topGap })
  }

  build() {
    Scroll() {
      Column() {
        Column() {
          Text('PREFERENCES')
            .fontSize(10)
            .letterSpacing(2)
            .fontColor(Tok.muted)
          Text('设置')
            .fontSize(26)
            .fontWeight(FontWeight.Bold)
            .fontColor(Tok.text)
            .margin({ top: 4 })
          Text('令牌、并发与本地存储')
            .fontSize(11)
            .fontColor(Tok.sub)
            .margin({ top: 4 })
        }
        .alignItems(HorizontalAlign.Start)
        .width('100%')
        .padding({ top: 16, bottom: 18 })

        // 访问令牌
        this.sectionTitle('访问令牌', '可选', 0)
        Column() {
          Text('模型搜索需要登录令牌')
            .fontSize(13)
            .fontWeight(FontWeight.Medium)
            .fontColor(Tok.text)
          Text('到 modelscope.cn → 头像 → 访问令牌 生成后粘贴。数据集搜索与全部下载均不需要令牌。')
            .fontSize(10)
            .fontColor(Tok.muted)
            .lineHeight(16)
            .margin({ top: 6 })

          Row() {
            TextInput({ placeholder: '粘贴 Access Token', text: this.token })
              .type(this.showToken ? InputType.Normal : InputType.Password)
              .layoutWeight(1)
              .height(42)
              .backgroundColor(Tok.chip)
              .borderRadius(11)
              .fontSize(12)
              .placeholderColor(Tok.muted)
              .onChange((value: string) => {
                this.token = value;
              })
            Text(this.showToken ? '隐藏' : '显示')
              .fontSize(11)
              .fontColor(Tok.primary)
              .padding({ left: 10, right: 4, top: 8, bottom: 8 })
              .onClick(() => {
                this.showToken = !this.showToken;
              })
          }
          .width('100%')
          .margin({ top: 12 })
        }
        .alignItems(HorizontalAlign.Start)
        .width('100%')
        .padding(16)
        .backgroundColor(Tok.card)
        .borderRadius(Tok.rCard)
        .shadow({ radius: 18, color: '#0B12200E', offsetX: 0, offsetY: 6 })

        // 下载参数
        this.sectionTitle('下载参数', '', 18)
        Column() {
          Row() {
            Text('并发任务数')
              .fontSize(12)
              .fontColor(Tok.text)
              .layoutWeight(1)
            Text(this.concurrency.toString() + ' 个')
              .fontSize(12)
              .fontWeight(FontWeight.Medium)
              .fontColor(Tok.primary)
          }
          .width('100%')

          Slider({
            value: this.concurrency,
            min: 1,
            max: 4,
            step: 1,
            style: SliderStyle.OutSet
          })
            .width('100%')
            .selectedColor(Tok.primary)
            .trackColor('#EDEBFF')
            .blockColor(Tok.card)
            .margin({ top: 4 })
            .onChange((value: number) => {
              this.concurrency = Math.round(value);
            })

          Column().width('100%').height(1).backgroundColor(Tok.line).margin({ top: 10, bottom: 12 })

          Text('默认分支 / 版本')
            .fontSize(12)
            .fontColor(Tok.text)
          TextInput({ placeholder: 'master', text: this.revision })
            .height(42)
            .width('100%')
            .backgroundColor(Tok.chip)
            .borderRadius(11)
            .fontSize(12)
            .placeholderColor(Tok.muted)
            .margin({ top: 8 })
            .onChange((value: string) => {
              this.revision = value;
            })
        }
        .alignItems(HorizontalAlign.Start)
        .width('100%')
        .padding(16)
        .backgroundColor(Tok.card)
        .borderRadius(Tok.rCard)
        .shadow({ radius: 18, color: '#0B12200E', offsetX: 0, offsetY: 6 })

        // 存储
        this.sectionTitle('本地存储', '', 18)
        Column() {
          Row() {
            Text('已占用')
              .fontSize(12)
              .fontColor(Tok.sub)
              .layoutWeight(1)
            Text(Fmt.size(this.usedSize))
              .fontSize(12)
              .fontWeight(FontWeight.Medium)
              .fontColor(Tok.text)
          }
          .width('100%')

          Text(this.dirPath)
            .fontSize(9)
            .fontColor(Tok.sub)
            .backgroundColor(Tok.chip)
            .borderRadius(9)
            .padding(9)
            .width('100%')
            .margin({ top: 10 })
            .copyOption(CopyOptions.LocalDevice)

          Text('模型 → models/，数据集 → datasets/，子目录为「命名空间__仓库名」。')
            .fontSize(10)
            .fontColor(Tok.muted)
            .lineHeight(15)
            .margin({ top: 8 })
        }
        .alignItems(HorizontalAlign.Start)
        .width('100%')
        .padding(16)
        .backgroundColor(Tok.card)
        .borderRadius(Tok.rCard)
        .shadow({ radius: 18, color: '#0B12200E', offsetX: 0, offsetY: 6 })

        // 关于
        this.sectionTitle('关于', '', 18)
        Column() {
          Text('ModelHub · 1.0.0')
            .fontSize(12)
            .fontWeight(FontWeight.Medium)
            .fontColor(Tok.text)
          Text('接口来自魔搭开放 API（modelscope.cn/api/v1）。大文件由 CDN 分发，系统下载服务承载断点续传。本应用只下载公开仓库，不做模型推理。')
            .fontSize(10)
            .fontColor(Tok.muted)
            .lineHeight(16)
            .margin({ top: 8 })
        }
        .alignItems(HorizontalAlign.Start)
        .width('100%')
        .padding(16)
        .backgroundColor(Tok.card)
        .borderRadius(Tok.rCard)
        .shadow({ radius: 18, color: '#0B12200E', offsetX: 0, offsetY: 6 })

        Button(this.saved.length > 0 ? this.saved : '保存设置')
          .width('100%')
          .height(48)
          .fontSize(14)
          .fontWeight(FontWeight.Medium)
          .backgroundColor(Tok.primary)
          .fontColor('#FFFFFF')
          .borderRadius(14)
          .shadow({ radius: 18, color: '#5B4BFF40', offsetX: 0, offsetY: 8 })
          .margin({ top: 20, bottom: 26 })
          .onClick(() => {
            this.save();
          })
      }
      .width('100%')
      .padding({ left: 16, right: 16 })
    }
    .width('100%')
    .height('100%')
    .backgroundColor(Tok.bg)
    .scrollBar(BarState.Off)
    .edgeEffect(EdgeEffect.Spring)
  }
}
