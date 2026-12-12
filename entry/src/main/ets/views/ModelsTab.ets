import { common } from '@kit.AbilityKit';
import { RepoSummary, SearchHit, RepoParams } from '../common/Types';
import { RECOMMENDED_MODELS } from '../common/Recommended';
import { Tok } from '../common/Design';
import { Fmt } from '../common/Format';
import { Err } from '../common/Err';
import { MsApi } from '../api/MsApi';
import { Settings } from '../service/Settings';

@Component
export struct ModelsTab {
  @State keyword: string = '';
  @State list: RepoSummary[] = [];
  @State loading: boolean = false;
  @State tip: string = '';
  @State hasToken: boolean = false;
  @State searched: boolean = false;

  aboutToAppear(): void {
    this.list = RECOMMENDED_MODELS;
    this.hasToken = Settings.token.length > 0;
    const ctx: common.UIAbilityContext | undefined = AppStorage.get<common.UIAbilityContext>('appContext');
    if (ctx !== undefined) {
      Settings.load(ctx).then(() => {
        this.hasToken = Settings.token.length > 0;
      }).catch((e: Error) => {
        this.tip = Err.text(e, '配置读取失败');
      });
    }
  }

  private open(id: string): void {
    const idx: number = id.indexOf('/');
    if (idx <= 0 || idx >= id.length - 1) {
      this.tip = '请输入 命名空间/模型名，例如 Qwen/Qwen2.5-0.5B-Instruct';
      return;
    }
    const params: RepoParams = {
      kind: 'model',
      namespace: id.substring(0, idx),
      name: id.substring(idx + 1)
    };
    this.getUIContext().getRouter().pushUrl({ url: 'pages/RepoDetail', params: params }).catch((e: Error) => {
      this.tip = Err.text(e, '页面跳转失败');
    });
  }

  private async doSearch(): Promise<void> {
    const kw: string = this.keyword.trim();
    if (kw.length === 0) {
      this.list = RECOMMENDED_MODELS;
      this.tip = '';
      this.searched = false;
      return;
    }
    if (kw.indexOf('/') > 0 && kw.indexOf(' ') < 0) {
      this.open(kw);
      return;
    }
    if (!this.hasToken) {
      this.tip = '模型搜索需要 Access Token（到「设置」填写）。也可直接输入 命名空间/模型名，例如 Qwen/Qwen2.5-0.5B-Instruct';
      return;
    }
    this.loading = true;
    this.tip = '';
    try {
      const hits: SearchHit[] = await MsApi.searchModels(kw, 1, 20, Settings.token);
      this.list = this.toSummaries(hits);
      this.searched = true;
      if (this.list.length === 0) {
        this.tip = '没有找到匹配的模型，换个关键词再试';
      }
    } catch (e) {
      this.tip = Err.text(e, '搜索失败');
    }
    this.loading = false;
  }

  private toSummaries(hits: SearchHit[]): RepoSummary[] {
    const out: RepoSummary[] = [];
    for (let i = 0; i < hits.length; i++) {
      const h: SearchHit = hits[i];
      out.push({
        namespace: h.namespace,
        name: h.name,
        kind: 'model',
        chineseName: h.chineseName,
        description: h.description,
        downloads: h.downloads,
        license: h.license,
        size: h.size
      });
    }
    return out;
  }

  build() {
    Column() {
      // 品牌渐变头部
      Column() {
        Text('MODELSCOPE')
          .fontSize(10)
          .letterSpacing(2)
          .fontColor('#FFFFFFB3')
        Text('模型库')
          .fontSize(28)
          .fontWeight(FontWeight.Bold)
          .fontColor('#FFFFFF')
          .margin({ top: 6 })
        Text('浏览权重、配置与分词文件，按需下载')
          .fontSize(12)
          .fontColor('#FFFFFFD9')
          .margin({ top: 4 })

        Row() {
          TextInput({ placeholder: '搜索模型，或输入 命名空间/模型名', text: this.keyword })
            .layoutWeight(1)
            .height(44)
            .backgroundColor('#F6F5FF')
            .borderRadius(12)
            .padding({ left: 14, right: 14 })
            .fontSize(13)
            .placeholderColor(Tok.muted)
            .onChange((value: string) => {
              this.keyword = value;
            })
            .onSubmit(() => {
              this.doSearch();
            })
          Button('搜索')
            .height(44)
            .width(62)
            .fontSize(13)
            .fontWeight(FontWeight.Medium)
            .backgroundColor('#FFFFFF')
            .fontColor(Tok.primaryDeep)
            .margin({ left: 8 })
            .onClick(() => {
              this.doSearch();
            })
        }
        .width('100%')
        .margin({ top: 16 })
      }
      .alignItems(HorizontalAlign.Start)
      .width('calc(100% - 32vp)')
      .padding({ left: 18, right: 18, top: 18, bottom: 18 })
      .linearGradient({ angle: 155, colors: [['#5B4BFF', 0.0], ['#9C6BFF', 1.0]] })
      .borderRadius(26)
      .margin({ left: 16, right: 16, top: 10 })

      if (this.tip.length > 0) {
        Row() {
          Column().width(3).height(14).backgroundColor(Tok.warn).borderRadius(2)
          Text(this.tip)
            .fontSize(11)
            .fontColor('#8A5A00')
            .layoutWeight(1)
            .margin({ left: 8 })
            .lineHeight(17)
        }
        .alignItems(VerticalAlign.Top)
        .width('calc(100% - 32vp)')
        .padding(10)
        .backgroundColor(Tok.warnSoft)
        .borderRadius(12)
        .margin({ left: 16, right: 16, top: 12 })
      }

      Row() {
        Text(this.searched ? '搜索结果' : '精选模型')
          .fontSize(15)
          .fontWeight(FontWeight.Medium)
          .fontColor(Tok.text)
        Text(this.list.length.toString() + ' 项')
          .fontSize(11)
          .fontColor(Tok.muted)
          .margin({ left: 8 })
        Blank()
        if (this.loading) {
          LoadingProgress().width(16).height(16).color(Tok.primary)
        }
      }
      .width('100%')
      .padding({ left: 20, right: 20, top: 18, bottom: 10 })

      if (this.list.length === 0) {
        this.emptyState()
      } else {
        List({ space: 10 }) {
          ForEach(this.list, (item: RepoSummary) => {
            ListItem() {
              this.card(item)
            }
          }, (item: RepoSummary) => item.namespace + '/' + item.name)
        }
        .layoutWeight(1)
        .width('100%')
        .padding({ left: 16, right: 16 })
        .scrollBar(BarState.Off)
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(Tok.bg)
  }

  @Builder
  emptyState() {
    Column() {
      Stack() {
        Column().width(104).height(104).backgroundColor(Tok.primarySoft).borderRadius(52)
        Column().width(64).height(64).backgroundColor('#DCD5FF').borderRadius(32)
        Column().width(20).height(20).backgroundColor(Tok.primary).borderRadius(10)
      }
      Text('没有匹配的模型').fontSize(14).fontColor(Tok.text).margin({ top: 18 })
      Text('换个关键词，或直接输入 命名空间/模型名')
        .fontSize(11)
        .fontColor(Tok.muted)
        .margin({ top: 6 })
    }
    .width('100%')
    .padding({ top: 48 })
    .layoutWeight(1)
  }

  @Builder
  card(item: RepoSummary) {
    Row() {
      Column()
        .width(3)
        .height(40)
        .borderRadius(2)
        .backgroundColor(Tok.primary)
        .opacity(0.85)

      Column() {
        Row() {
          Text(item.name)
            .fontSize(15)
            .fontWeight(FontWeight.Medium)
            .fontColor(Tok.text)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .layoutWeight(1)
          Text(item.license.length > 0 ? item.license : '未声明')
            .fontSize(9)
            .fontColor(Tok.sub)
            .backgroundColor(Tok.chip)
            .borderRadius(6)
            .padding({ left: 6, right: 6, top: 2, bottom: 2 })
            .maxLines(1)
        }
        .width('100%')

        Text(item.chineseName.length > 0 ? item.chineseName : item.namespace + '/' + item.name)
          .fontSize(11)
          .fontColor(Tok.primary)
          .margin({ top: 4 })
          .maxLines(1)

        Text(item.description.length > 0 ? item.description : '暂无描述')
          .fontSize(11)
          .fontColor(Tok.sub)
          .lineHeight(17)
          .margin({ top: 5 })
          .maxLines(2)
          .textOverflow({ overflow: TextOverflow.Ellipsis })

        Row() {
          Text('下载 ' + Fmt.count(item.downloads))
            .fontSize(10)
            .fontColor(Tok.muted)
          Blank()
          Text('查看文件 ›')
            .fontSize(11)
            .fontColor(Tok.primary)
        }
        .width('100%')
        .margin({ top: 9 })
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)
      .margin({ left: 12 })
    }
    .alignItems(VerticalAlign.Top)
    .padding(14)
    .width('100%')
    .backgroundColor(Tok.card)
    .borderRadius(Tok.rCard)
    .shadow({ radius: 18, color: '#0B122010', offsetX: 0, offsetY: 6 })
    .onClick(() => {
      this.open(item.namespace + '/' + item.name);
    })
  }
}
