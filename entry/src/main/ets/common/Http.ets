import { http } from '@kit.NetworkKit';
import { Const } from './Constants';
import { Err } from './Err';
import { AuthHeader } from './AuthHeader';

/**
 * 极简 HTTP 客户端：所有魔搭 JSON 接口都通过它访问
 * 说明：http 模块默认跟随 3xx 重定向，模型/数据集的 LFS 文件会跳转到 CDN，此处同样受益。
 */
export class Http {
  static async get(url: string, token: string): Promise<string> {
    return Http.send(url, http.RequestMethod.GET, '', token);
  }

  static async post(url: string, body: string, token: string): Promise<string> {
    return Http.send(url, http.RequestMethod.POST, body, token);
  }

  static async put(url: string, body: string, token: string): Promise<string> {
    return Http.send(url, http.RequestMethod.PUT, body, token);
  }

  private static async send(url: string, method: http.RequestMethod, body: string, token: string): Promise<string> {
    // 网络抖动重试一次（仅对 GET/POST 的空副作用请求安全，这里都是只读接口）
    try {
      return await Http.sendOnce(url, method, body, token);
    } catch (e) {
      const msg: string = Err.text(e, '');
      if (msg.indexOf('HTTP 4') === 0 || msg.indexOf('需要登录') === 0) {
        throw e as Error;
      }
      return await Http.sendOnce(url, method, body, token);
    }
  }

  private static async sendOnce(url: string, method: http.RequestMethod, body: string, token: string): Promise<string> {
    const client = http.createHttp();
    try {
      const header: Record<string, string> = {
        'User-Agent': Const.UA,
        'Accept': 'application/json'
      };
      // 优先使用显式传入的 token，其次网页登录 Cookie，最后是本地保存的 token
      const explicit: string = token.length > 0 ? token : AuthHeader.token;
      if (explicit.length > 0) {
        header['Authorization'] = 'Bearer ' + explicit;
      } else if (AuthHeader.cookie.length > 0) {
        header['Cookie'] = AuthHeader.cookie;
      }
      const options: http.HttpRequestOptions = {
        method: method,
        header: header,
        extraData: body,
        expectDataType: http.HttpDataType.STRING,
        usingCache: false,
        connectTimeout: 20000,
        readTimeout: 60000
      };
      const resp: http.HttpResponse = await client.request(url, options);
      const text: string = resp.result as string;
      if (resp.responseCode === 401 || resp.responseCode === 403) {
        throw new Error('需要登录令牌（HTTP ' + resp.responseCode.toString() + '）：到「设置」填写魔搭 Access Token');
      }
      if (resp.responseCode < 200 || resp.responseCode >= 300) {
        const detail: string = text.length > 0 ? Http.brief(text) : '';
        throw new Error('HTTP ' + resp.responseCode.toString() + (detail.length > 0 ? ' ' + detail : ''));
      }
      return text;
    } finally {
      client.destroy();
    }
  }

  private static brief(text: string): string {
    const t: string = text.length > 180 ? text.substring(0, 180) : text;
    return t.replace(/\s+/g, ' ');
  }
}
