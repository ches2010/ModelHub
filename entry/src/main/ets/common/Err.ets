/**
 * 统一异常文案提取（catch 到的对象不一定是 Error）
 */
export class Err {
  static text(e: Object, fallback: string): string {
    const err: Error = e as Error;
    const m: string = err.message;
    if (typeof m === 'string' && m.length > 0) {
      return m;
    }
    return fallback;
  }
}
