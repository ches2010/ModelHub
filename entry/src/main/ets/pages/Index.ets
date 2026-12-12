import { Tok } from '../common/Design';
import { ModelsTab } from '../views/ModelsTab';
import { DatasetsTab } from '../views/DatasetsTab';
import { DownloadsTab } from '../views/DownloadsTab';
import { SettingsTab } from '../views/SettingsTab';

const TAB_LABELS: string[] = ['模型', '数据集', '下载', '设置'];

@Entry
@Component
struct Index {
  @State currentIndex: number = 0;

  @Builder
  navItem(label: string, index: number) {
    Column() {
      Column()
        .width(5)
        .height(5)
        .borderRadius(3)
        .backgroundColor(this.currentIndex === index ? Tok.primary : '#00000000')
        .margin({ bottom: 4 })
      Text(label)
        .fontSize(12)
        .fontWeight(this.currentIndex === index ? FontWeight.Bold : FontWeight.Normal)
        .fontColor(this.currentIndex === index ? Tok.primary : Tok.muted)
    }
    .layoutWeight(1)
    .height(46)
    .justifyContent(FlexAlign.Center)
    .backgroundColor(this.currentIndex === index ? Tok.primarySoft : '#00000000')
    .borderRadius(14)
    .margin({ left: 4, right: 4 })
    .onClick(() => {
      this.currentIndex = index;
    })
  }

  build() {
    Column() {
      Column() {
        if (this.currentIndex === 0) {
          ModelsTab()
        } else if (this.currentIndex === 1) {
          DatasetsTab()
        } else if (this.currentIndex === 2) {
          DownloadsTab()
        } else {
          SettingsTab()
        }
      }
      .layoutWeight(1)
      .width('100%')
      .clip(true)

      Row() {
        ForEach(TAB_LABELS, (label: string, index: number) => {
          this.navItem(label, index)
        }, (label: string) => label)
      }
      .width('100%')
      .padding({ left: 12, right: 12, top: 8, bottom: 6 })
      .backgroundColor(Tok.card)
      .borderRadius({ topLeft: 22, topRight: 22 })
      .shadow({ radius: 24, color: '#0B122018', offsetX: 0, offsetY: -4 })
    }
    .width('100%')
    .height('100%')
    .backgroundColor(Tok.bg)
  }
}
