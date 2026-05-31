import { HomeTab } from './Home';
import { StudyTab } from './StudyTab';
import { MineTab } from './MineTab';

@Entry
@Component
struct MainPage {
  @State currentIndex: number = 0;
  private controller: TabsController = new TabsController();

  // AI辅助参考：豆包 App, 2026-04，参考 AppStorage 概念解释；
  // globalRefreshSignal 时间戳信令方案为项目组结合实际实现。
  onPageShow() {
    AppStorage.setOrCreate('globalRefreshSignal', Date.now());
  }

  @Builder TabBuilder(title: string, targetIndex: number, selectedImg: ResourceStr, normalImg: ResourceStr) {
    Column() {
      Image(this.currentIndex === targetIndex ? selectedImg : normalImg)
        .size({ width: 24, height: 24 })
      Text(title)
        .fontColor(this.currentIndex === targetIndex ? '#007AFF' : '#999')
        .fontSize(10)
        .margin({ top: 4 })
    }
    .width('100%')
    .height(50)
    .justifyContent(FlexAlign.Center)
    .onClick(() => {
      this.currentIndex = targetIndex;
      this.controller.changeIndex(this.currentIndex);
    })
  }

  build() {
    Tabs({ barPosition: BarPosition.End, controller: this.controller }) {
      // Tab 1: 首页
      TabContent() {
        HomeTab()
      }
      .tabBar(this.TabBuilder('首页', 0, $r('app.media.home_icon'), $r('app.media.home_icon')))

      // Tab 2: 学习
      TabContent() {
        StudyTab()
      }
      .tabBar(this.TabBuilder('学习中心', 1, $r('app.media.study_icon'), $r('app.media.study_icon')))

      // Tab 3: 我的
      TabContent() {
        MineTab()
      }
      .tabBar(this.TabBuilder('我的', 2, $r('app.media.mine_icon'), $r('app.media.mine_icon')))
    }
    .onChange((index: number) => {
      // AI辅助参考：豆包 App, 2026-04，参考 AppStorage 概念解释；
      // globalRefreshSignal 时间戳信令方案为项目组结合实际实现。
      this.currentIndex = index;
      AppStorage.setOrCreate('globalRefreshSignal', Date.now());
    })
  }
}