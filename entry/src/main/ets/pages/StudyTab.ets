import router from '@ohos.router';
import { http } from '@kit.NetworkKit';
import { preferences } from '@kit.ArkData';
import { fileIo } from '@kit.CoreFileKit';
import { AppConfig } from '../common/AppConfig';

interface LocalUserCache {
  userId: number;
}

interface StudyRecord {
  date: string;
}

class RecordsResponse {
  statusCode: number = 0;
  data: StudyRecord[] = [];
}

@Component
export struct StudyTab {
  @State learnedCount: number = 0;
  @State dailyGoal: number = 20;
  @State progressValue: number = 0;

  // ---【核心修改 2：监听全局信号】---
  // @StorageProp 关联全局的 'globalRefreshSignal'
  // @Watch 监控这个值，一旦变化（MainPage 发信号了），就执行 'onSignalChange' 方法
  @StorageProp('globalRefreshSignal') @Watch('onSignalChange') refreshSignal: number = 0;

  aboutToAppear() {
    this.refreshData();
  }

  // 这里的 onPageShow 是无效的，可以删掉，或者留着也无所谓，反正不执行
  // onPageShow() { this.refreshData(); }

  // ---【核心修改 3：信号变化时的回调】---
  onSignalChange() {
    console.info('StudyTab 收到刷新信号，开始更新数据...');
    this.refreshData();
  }

  async refreshData() {
    await this.loadDailyGoal();
    await this.fetchTodayProgress();
  }

  private async loadDailyGoal() {
    try {
      const prefs = await preferences.getPreferences(getContext(this), 'user_prefs');
      this.dailyGoal = await prefs.get('dailyGoal', 20) as number;
    } catch (e) {}
  }

  private async fetchTodayProgress() {
    try {
      let userId = 0;
      const context = getContext(this);
      const filePath = context.filesDir + '/user_info.json';

      if (fileIo.accessSync(filePath)) {
        const content = fileIo.readTextSync(filePath);
        if (content) {
          const userInfo = JSON.parse(content) as LocalUserCache;
          userId = userInfo.userId || 0;
        }
      }

      if (userId === 0) return;

      const httpRequest = http.createHttp();
      const url = `${AppConfig.BASE_URL}/Records/List?userId=${userId}`;
      // 添加时间戳防止缓存
      const noCacheUrl = `${url}&t=${new Date().getTime()}`;

      const resp = await httpRequest.request(noCacheUrl, { method: http.RequestMethod.GET });

      if (resp.responseCode === 200) {
        const res = JSON.parse(resp.result as string) as RecordsResponse;
        if (res.statusCode === 200 && res.data) {
          const today = new Date();
          const todayStr = `${today.getFullYear()}-${String(today.getMonth() + 1).padStart(2, '0')}-${String(today.getDate()).padStart(2, '0')}`;

          const todayRecords = res.data.filter(item => {
            return item.date.includes(todayStr) || item.date.startsWith(todayStr);
          });

          this.learnedCount = todayRecords.length;
          // 防止分母为0导致计算错误
          const goal = this.dailyGoal > 0 ? this.dailyGoal : 20;
          this.progressValue = Math.min((this.learnedCount / goal) * 100, 100);
        }
      }
    } catch (e) {
      console.error('获取进度失败:', JSON.stringify(e));
    }
  }

  build() {
    Column() {
      // 顶部标题
      Text('学习中心')
        .fontSize(24)
        .fontWeight(FontWeight.Bold)
        .margin({ top: 20, bottom: 20, left: 16 })
        .width('100%')

      Scroll() {
        Column({ space: 24 }) {
          // 1. 学习进度卡片
          Column() {
            Row() {
              Text('今日任务').fontSize(16).fontWeight(FontWeight.Bold)
              Blank()
              Text(`${this.progressValue.toFixed(0)}%`).fontSize(14).fontColor('#007AFF')
            }.width('100%').margin({ bottom: 10 })

            Progress({ value: this.learnedCount, total: this.dailyGoal, type: ProgressType.Linear })
              .color('#007AFF')
              .style({ strokeWidth: 10 })

            Text(`已学习 ${this.learnedCount}/${this.dailyGoal} 个单词`)
              .fontSize(12).fontColor('#999').margin({ top: 8 })
          }
          .width('92%')
          .padding(20)
          .backgroundColor(Color.White)
          .borderRadius(16)
          .shadow({ radius: 10, color: '#05000000', offsetY: 5 })

          // 2. 核心功能入口
          Column({ space: 16 }) {
            Text('开始学习').fontSize(18).fontWeight(FontWeight.Bold).width('92%')

            Grid() {
              GridItem() {
                this.FunctionCard('📚', '单词学习', 'pages/WordLearning', '#E3F2FD')
              }
              GridItem() {
                this.FunctionCard('📖', '单词库', 'pages/WordLibrary', '#E8F5E9')
              }
              GridItem() {
                this.FunctionCard('🔄', '复习模式', 'pages/WordCarousel', '#FFF3E0')
              }
              GridItem() {
                this.FunctionCard('📊', '学习记录', 'pages/StudyRecords', '#F3E5F5')
              }
              GridItem() {
                this.FunctionCard('⭐', '我的收藏', 'pages/FavoritesPage', '#E1BEE7')
              }
              GridItem() {
                this.FunctionCard('🎧', '听力训练', 'pages/ListeningPage', '#E0F7FA')
              }
            }
            .columnsTemplate('1fr 1fr')
            .rowsGap(12)
            .columnsGap(12)
            .padding({ left: 16, right: 16 })
            .height(380)
          }

          Blank().height(40)
        }
        .width('100%')
      }
      .layoutWeight(1)
      .scrollBar(BarState.Off)
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#F7F8FA')
  }

  @Builder
  FunctionCard(icon: string, title: string, pageUrl: string, bgColor: string) {
    Column() {
      Text(icon).fontSize(32).margin({ bottom: 8 })
      Text(title).fontSize(16).fontWeight(FontWeight.Medium).fontColor('#333')
    }
    .width('100%')
    .height(110)
    .backgroundColor(bgColor)
    .borderRadius(16)
    .justifyContent(FlexAlign.Center)
    .onClick(() => {
      router.pushUrl({ url: pageUrl });
    })
  }
}