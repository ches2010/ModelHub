import { AuthHeader } from '../common/AuthHeader';
import { UserInfoData } from '../common/Types';
import { Log } from '../common/Logger';
import { MsApi } from '../api/MsApi';
import { Settings } from './Settings';

/**
 * 魔搭登录态管理
 *
 * 魔搭网页登录走阿里 passport（密码/短信/扫码），没有对外开放的密码登录 API，
 * 因此 App 内用 Web 组件承载官方登录页，登录成功后读取 WebView 的 Cookie，
 * 再用 Cookie 调用 /api/v1/users/info 校验身份。
 */
export class Auth {
  static async me(): Promise<UserInfoData> {
    return await MsApi.usersInfo();
  }

  /** 用 WebView 里拿到的 Cookie 完成登录；失败时回滚，避免污染已有状态 */
  static async loginWithCookie(cookie: string): Promise<UserInfoData> {
    const previous: string = AuthHeader.cookie;
    AuthHeader.cookie = cookie;
    try {
      const info: UserInfoData = await Auth.me();
      const name: string = info.UserName !== undefined ? info.UserName : '';
      if (name.length === 0) {
        throw new Error('登录信息无效');
      }
      await Settings.setAuthCookie(cookie);
      await Settings.setUserName(name);
      Log.i('Auth', 'login ok: ' + name);
      return info;
    } catch (e) {
      AuthHeader.cookie = previous;
      throw e as Error;
    }
  }

  /** 重新用已保存的 Cookie 校验（启动或下拉刷新时） */
  static async refresh(): Promise<UserInfoData | undefined> {
    if (Settings.cookie.length === 0) {
      return undefined;
    }
    try {
      const info: UserInfoData = await Auth.me();
      const name: string = info.UserName !== undefined ? info.UserName : '';
      if (name.length > 0 && name !== Settings.userName) {
        await Settings.setUserName(name);
      }
      return info;
    } catch (e) {
      Log.w('Auth', 'cookie expired');
      await Settings.clearLogin();
      return undefined;
    }
  }

  static async logout(): Promise<void> {
    await Settings.clearLogin();
  }
}
