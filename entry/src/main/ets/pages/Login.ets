import { webview } from '@kit.ArkWeb';
import { Tok } from '../common/Design';
import { Err } from '../common/Err';
import { UserInfoData } from '../common/Types';
import { Auth } from '../service/Auth';

/**
 * 魔搭登录：Web 组件承载官方登录页（passport），
 * 登录完成后读取 WebView Cookie，用 /api/v1/users/info 校验身份。
 */
@Entry
@Component
struct Login {
  @State tip: string = '在下方完成登录，App 会自动识别';
  @State busy: boolean = false;
  @State ok: boolean = false;
  private controller: webview.WebviewController = new webview.WebviewController();
  private timer: number = -1;
  private lastCookie: string = '';
  private lastCheck: number = 0;
  private settled: boolean = false;

  aboutToAppear(): void {
    this.timer = setInterval(() => {
      this.tick();
    }, 1200);
  }

  aboutToDisappear(): void {
    if (this.timer >= 0) {
      clearInterval(this.timer);
      this.timer = -1;
    }
  }

  private readCookie(): string {
    try {
      return webview.WebCookieManager.fetchCookieSync('https://www.modelscope.cn');
    } catch (e) {
      return '';
    }
  }

  private tick(): void {
    if (this.settled || this.busy) {
      return;
    }
    const cookie: string = this.readCookie();
    if (cookie.length === 0 || cookie.indexOf('=') < 0) {
      return;
    }
    const now: number = Date.now();
    if (cookie === this.lastCookie && now - this.lastCheck < 3000) {
      return;
    }
    this.lastCookie = cookie;
    this.lastCheck = now;
    this.verify(cookie);
  }

  private async verify(cookie: string): Promise<void> {
    this.busy = true;
    try {
      const info: UserInfoData = await Auth.loginWithCookie(cookie);
      const name: string = info.UserName !== undefined ? info.UserName : '';
      this.ok = true;
      this.settled = true;
      this.tip = '已登录：' + name + '，正在返回…';
      setTimeout(() => {
        this.getUIContext().getRouter().back();
      }, 700);
    } catch (e) {
      this.tip = '等待登录完成…';
    }
    this.busy = false;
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
            this.getUIContext().getRouter().back();
          })
        Column() {
          Text('登录魔搭')
            .fontSize(15)
            .fontWeight(FontWeight.Medium)
            .fontColor(Tok.text)
          Text('登录态仅保存在本机，可随时退出')
            .fontSize(10)
            .fontColor(Tok.muted)
            .margin({ top: 2 })
        }
        .alignItems(HorizontalAlign.Start)
        .margin({ left: 8 })
        .layoutWeight(1)
        if (this.busy && !this.ok) {
          LoadingProgress().width(18).height(18).color(Tok.primary)
        }
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)
      .padding({ left: 12, right: 16, top: 6, bottom: 6 })

      Column() {
        Web({ src: 'https://www.modelscope.cn/login', controller: this.controller })
          .javaScriptAccess(true)
          .domStorageAccess(true)
          .fileAccess(false)
          .zoomAccess(false)
          .onPageEnd(() => {
            this.tick();
          })
          .width('100%')
          .layoutWeight(1)
      }
      .width('100%')
      .layoutWeight(1)
      .borderRadius(0)
      .clip(true)

      Row() {
        Column()
          .width(6)
          .height(6)
          .borderRadius(3)
          .backgroundColor(this.ok ? Tok.ok : (this.busy ? Tok.primary : Tok.muted))
        Text(this.tip)
          .fontSize(11)
          .fontColor(this.ok ? Tok.ok : Tok.sub)
          .layoutWeight(1)
          .margin({ left: 8 })
          .maxLines(2)
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)
      .padding({ left: 16, right: 16, top: 10, bottom: 10 })
      .backgroundColor(Tok.card)
    }
    .width('100%')
    .height('100%')
    .backgroundColor(Tok.bg)
  }
}
