/**
 * 视觉令牌：全站唯一的颜色 / 圆角 / 间距来源
 * 设计意图：深空紫为品牌色，浅雾灰为底，卡片以极轻阴影浮起，信息用字重与色阶分层。
 */
export class Tok {
  // 品牌
  static readonly primary: string = '#5B4BFF';
  static readonly primaryDeep: string = '#3F2EDB';
  static readonly primarySoft: string = '#EEEBFF';
  static readonly primaryLine: string = '#D9D2FF';
  // 数据集主题色
  static readonly accent: string = '#00B39B';
  static readonly accentSoft: string = '#E3FAF5';

  // 文本
  static readonly text: string = '#0F1222';
  static readonly sub: string = '#5D6472';
  static readonly muted: string = '#9BA2B0';
  static readonly onBrand: string = '#FFFFFF';

  // 面
  static readonly bg: string = '#F5F6FA';
  static readonly card: string = '#FFFFFF';
  static readonly line: string = '#EDEFF5';
  static readonly chip: string = '#F2F3F8';

  // 语义
  static readonly ok: string = '#12B76A';
  static readonly okSoft: string = '#E8FBF1';
  static readonly warn: string = '#F79009';
  static readonly warnSoft: string = '#FFF7E8';
  static readonly err: string = '#F04438';
  static readonly errSoft: string = '#FEF1F0';

  // 渐变端点
  static readonly heroFrom: string = '#5B4BFF';
  static readonly heroTo: string = '#9C6BFF';
  static readonly heroAngle: number = 155;

  // 圆角
  static readonly rHero: number = 26;
  static readonly rCard: number = 20;
  static readonly rInner: number = 14;
  static readonly rChip: number = 8;

  // 间距
  static readonly pagePad: number = 16;
  static readonly gap: number = 12;
}
