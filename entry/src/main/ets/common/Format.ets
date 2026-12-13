/**
 * 展示层格式化工具
 */
export class Fmt {
  static size(bytes: number): string {
    if (bytes <= 0) {
      return '0 B';
    }
    const units: string[] = ['B', 'KB', 'MB', 'GB', 'TB'];
    let v: number = bytes;
    let i: number = 0;
    while (v >= 1024 && i < units.length - 1) {
      v = v / 1024;
      i++;
    }
    const fixed: number = i === 0 ? 0 : (v >= 100 ? 0 : (v >= 10 ? 1 : 2));
    return v.toFixed(fixed) + ' ' + units[i];
  }

  static speed(bytesPerSec: number): string {
    if (bytesPerSec <= 0) {
      return '—';
    }
    return Fmt.size(bytesPerSec) + '/s';
  }

  static count(n: number): string {
    if (n >= 100000000) {
      return (n / 100000000).toFixed(1) + '亿';
    }
    if (n >= 10000) {
      return (n / 10000).toFixed(1) + '万';
    }
    return n.toString();
  }

  static dateFromSeconds(sec: number): string {
    if (sec <= 0) {
      return '';
    }
    const d = new Date(sec * 1000);
    const m: number = d.getMonth() + 1;
    const day: number = d.getDate();
    const mm: string = m < 10 ? '0' + m.toString() : m.toString();
    const dd: string = day < 10 ? '0' + day.toString() : day.toString();
    return d.getFullYear().toString() + '-' + mm + '-' + dd;
  }

  static percent(received: number, total: number): number {
    if (total <= 0) {
      return 0;
    }
    const p: number = (received / total) * 100;
    if (p > 100) {
      return 100;
    }
    return p;
  }

  /** 剩余时间：剩余字节数 / 当前速度（字节每秒） */
  static eta(remainingBytes: number, bytesPerSec: number): string {
    if (remainingBytes <= 0) {
      return '已完成';
    }
    if (bytesPerSec <= 0) {
      return '—';
    }
    const sec: number = Math.round(remainingBytes / bytesPerSec);
    if (sec < 1) {
      return '即将完成';
    }
    if (sec < 60) {
      return sec.toString() + ' 秒';
    }
    if (sec < 3600) {
      const m: number = Math.floor(sec / 60);
      const s: number = sec % 60;
      return m.toString() + ' 分 ' + s.toString() + ' 秒';
    }
    const h: number = Math.floor(sec / 3600);
    const m2: number = Math.floor((sec % 3600) / 60);
    if (h >= 24) {
      const d: number = Math.floor(h / 24);
      return d.toString() + ' 天 ' + (h % 24).toString() + ' 小时';
    }
    return h.toString() + ' 小时 ' + m2.toString() + ' 分';
  }

  /** 取扩展名缩写，用于文件徽标（最多 3 字符） */
  static ext(path: string): string {
    const name: string = Fmt.shortName(path);
    const dot: number = name.lastIndexOf('.');
    if (dot <= 0 || dot >= name.length - 1) {
      return 'FILE';
    }
    const raw: string = name.substring(dot + 1).toUpperCase();
    return raw.length > 3 ? raw.substring(0, 3) : raw;
  }

  static shortName(path: string): string {
    const idx: number = path.lastIndexOf('/');
    return idx >= 0 ? path.substring(idx + 1) : path;
  }
}
