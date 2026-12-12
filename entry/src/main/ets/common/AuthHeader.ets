/**
 * 全局认证状态：Web 登录得到的 Cookie 或手动填写的 Access Token
 * 由 Settings 负责写入，Http 负责读取，避免 service 与 network 互相依赖。
 */
export class AuthHeader {
  /** 魔搭网页登录后的 Cookie 串（形如 acw_tc=...; m_session_id=...） */
  static cookie: string = '';
  /** 手动填写的 Access Token */
  static token: string = '';

  static hasAuth(): boolean {
    return AuthHeader.cookie.length > 0 || AuthHeader.token.length > 0;
  }
}
