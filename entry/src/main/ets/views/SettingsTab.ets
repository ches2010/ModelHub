import { common, bundleManager } from '@kit.AbilityKit';
import { Tok } from '../common/Design';
import { Fmt } from '../common/Format';
import { Err } from '../common/Err';
import { Settings } from '../service/Settings';
import { Store } from '../service/Store';
import { Auth } from '../service/Auth';
import { DlMgr } from '../service/DownloadManager';

@Component
export struct SettingsTab {
  @State token: string = '';
  @State revision: string = 'master';
  @State concurrency: number = 2;
  @State showToken: boolean = false;
  @State saved: string = '';
  @State usedSize: number = 0;
  @State loggedIn: boolean = false;
  @State accountName: string = '';
  @State versionText: string = '';
  @State storeLabel: string = '';
  @State storePath: string = '';
  private accountTimer: number = -1;

  aboutToAppear(): void {
    this.token = Settings.token;
    this.revision = Settings.revision;
    this.concurrency = Settings.concurrency;
    this.refreshStore();
    this.syncAccount();
    try {
      const info = bundleManager.getBundleInfoForSelfSync(bundleManager.BundleFlag.GET_BUNDLE_INFO_DEFAULT);
      this.versionText = 'v' + info.versionName + ' · ' + info.versionCode.toString();
    } catch (e) {
      this.versionText = '';
    }
    this.accountTimer = setInterval(() => {
      this.syncAccount();
    try {
      const info = bundleManager.getBundleInfoForSelfSync(bundleManager.BundleFlag.GET_BUNDLE_INFO_DEFAULT);
      this.versionText = 'v' + info.versionName + ' · ' + info.versionCode.toString();
    } catch (e) {
      this.versionText = '';
    }
    }, 2000);
    const ctx: common.UIAbilityContext | undefined = AppStorage.get<common.UIAbilityContext>('appContext');
    if (ctx !== undefined) {
      Settings.load(ctx).then(() => {
        this.token = Settings.token;
        this.revision = Settings.revision;
        this.concurrency = Settings.concurrency;
        DlMgr.maxConcurrent = this.concurrency;
        this.refreshStore();
      }).catch((e: Error) => {
        this.saved = Err.text(e, '配置读取失败');
      });
    }
  }

  aboutToDisappear(): void {
    if (this.accountTimer >= 0) {
      clearInterval(this.accountTimer);
      this.accountTimer = -1;
    }
  }

  private refreshStore(): void {
    this.storeLabel = Store.rootLabel();
    this.storePath = Store.rootPath();
    this.usedSize = Store.totalSize();
  }

  private async pickDir(): Promise<void> {
    try {
      const uri: string = await Store.pickDirectory();
      if (uri.length === 0) {
        return;
      }
      await Settings.setStorage(uri);
      this.refreshStore();
      this.saved = '下载位置已切换';
      setTimeout(() => {
        this.saved = '';
      }, 1600);
    } catch (e) {
      this.saved = Err.text(e, '选择目录失败');
    }
  }

  private async resetDir(): Promise<void> {
    await Settings.setStorage('');
    this.refreshStore();
  }

  private openFiles(): void {
    this.getUIContext().getRouter().pushUrl({ url: 'pages/Files' }).catch((e: Error) => {
      this.saved = Err.text(e, '无法打开文件页');
    });
  }

  private syncAccount(): void {
    this.loggedIn = Settings.loggedIn;
    this.accountName = Settings.userName;
  }

  private doLogin(): void {
    this.getUIContext().getRouter().pushUrl({ url: 'pages/Login' }).catch((e: Error) => {
      this.saved = Err.text(e, '无法打开登录页');
    });
  }

  private async doLogout(): Promise<void> {
    await Auth.logout();
    this.loggedIn = false;
    this.accountName = '';
    this.saved = '已退出登录';
    setTimeout(() => {
      this.saved = '';
    }, 1500);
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

        // 账户
        this.sectionTitle('账户', '魔搭登录', 0)
        Row() {
          Column() {
            Text(this.accountName.length > 0 ? this.accountName.substring(0, 1).toUpperCase() : '?')
              .fontSize(16)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.loggedIn ? Tok.primary : Tok.muted)
          }
          .width(44)
          .height(44)
          .justifyContent(FlexAlign.Center)
          .backgroundColor(this.loggedIn ? Tok.primarySoft : Tok.chip)
          .borderRadius(22)

          Column() {
            Text(this.loggedIn ? this.accountName : '未登录')
              .fontSize(14)
              .fontWeight(FontWeight.Medium)
              .fontColor(Tok.text)
            Text(this.loggedIn ? '已登录魔搭 · 可搜索模型、访问私有仓库'
              : '登录后可搜索模型、访问私有仓库')
              .fontSize(10)
              .fontColor(Tok.muted)
              .margin({ top: 3 })
              .maxLines(2)
          }
          .alignItems(HorizontalAlign.Start)
          .layoutWeight(1)
          .margin({ left: 12 })

          if (this.loggedIn) {
            Text('退出')
              .fontSize(11)
              .fontColor(Tok.sub)
              .padding({ left: 10, right: 10, top: 6, bottom: 6 })
              .backgroundColor(Tok.chip)
              .borderRadius(9)
              .onClick(() => {
                this.doLogout();
              })
          } else {
            Button('登录')
              .height(34)
              .fontSize(12)
              .fontWeight(FontWeight.Medium)
              .backgroundColor(Tok.primary)
              .fontColor('#FFFFFF')
              .borderRadius(10)
              .onClick(() => {
                this.doLogin();
              })
          }
        }
        .width('100%')
        .alignItems(VerticalAlign.Center)
        .padding(16)
        .backgroundColor(Tok.card)
        .borderRadius(Tok.rCard)
        .shadow({ radius: 18, color: '#0B12200E', offsetX: 0, offsetY: 6 })

        // 访问令牌
        this.sectionTitle('访问令牌', '可选 · 与网页登录二选一', 18)
        Column() {
          Text('手动 Access Token')
            .fontSize(13)
            .fontWeight(FontWeight.Medium)
            .fontColor(Tok.text)
          Text('不想在 App 内登录时，可到 modelscope.cn → 头像 → 访问令牌 生成后粘贴；Token 优先于网页登录。数据集搜索与公开仓库下载都不需要。')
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

        // 下载位置
        this.sectionTitle('下载位置', '可更改', 18)
        Column() {
          Row() {
            Column() {
              Text(this.storeLabel)
                .fontSize(13)
                .fontWeight(FontWeight.Medium)
                .fontColor(Tok.text)
              Text(this.storePath)
                .fontSize(9)
                .fontColor(Tok.muted)
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
                .margin({ top: 3 })
            }
            .alignItems(HorizontalAlign.Start)
            .layoutWeight(1)

            Text('更改')
              .fontSize(11)
              .fontColor(Tok.primary)
              .padding({ left: 10, right: 10, top: 6, bottom: 6 })
              .backgroundColor(Tok.primarySoft)
              .borderRadius(9)
              .onClick(() => {
                this.pickDir();
              })
          }
          .width('100%')
          .alignItems(VerticalAlign.Center)

          if (Store.isCustom()) {
            Row() {
              Text('公共目录授权在应用重启后可能失效，失效时重新选择即可。')
                .fontSize(9)
                .fontColor(Tok.muted)
                .layoutWeight(1)
                .lineHeight(14)
              Text('恢复默认')
                .fontSize(10)
                .fontColor(Tok.sub)
                .padding({ left: 8, right: 8, top: 5, bottom: 5 })
                .backgroundColor(Tok.chip)
                .borderRadius(8)
                .onClick(() => {
                  this.resetDir();
                })
            }
            .width('100%')
            .alignItems(VerticalAlign.Center)
            .margin({ top: 10 })
          }

          Column().width('100%').height(1).backgroundColor(Tok.line).margin({ top: 12, bottom: 12 })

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

          Row() {
            Text('查看已下载文件')
              .fontSize(11)
              .fontColor(Tok.primary)
              .layoutWeight(1)
            Text('›')
              .fontSize(15)
              .fontColor(Tok.muted)
          }
          .width('100%')
          .alignItems(VerticalAlign.Center)
          .padding({ top: 10, bottom: 6 })
          .onClick(() => {
            this.openFiles();
          })

          Text('私有目录卸载即清理，文件管理器不可见；公共目录（如「下载」）可直接在文件管理器浏览。')
            .fontSize(9)
            .fontColor(Tok.muted)
            .lineHeight(14)
            .margin({ top: 6 })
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
          Text(this.versionText.length > 0 ? 'ModelHub · ' + this.versionText : 'ModelHub')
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
