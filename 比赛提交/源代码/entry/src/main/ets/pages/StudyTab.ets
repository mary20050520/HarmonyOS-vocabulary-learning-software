import router from '@ohos.router';
import { preferences } from '@kit.ArkData';
import { fileIo } from '@kit.CoreFileKit';
import { LocalDataService, type LocalStudyRecord } from '../common/LocalDataService';
import { generateDailyPlan, resolveMode, type ReviewMode, type StudyRecordLite } from '../common/ReviewScheduler';

interface LocalUserCache {
  userId: number;
}

class StudyRecordLiteModel {
  wordId: string = '';
  date: string = '';
  result: 'correct' | 'wrong' = 'wrong';
  timeSpent: number = 0;
}

@Component
export struct StudyTab {
  @State learnedCount: number = 0;
  @State dailyGoal: number = 20;
  @State progressValue: number = 0;
  @State planMode: ReviewMode = 'standard';
  @State reviewDueCount: number = 0;
  @State selectedReviewCount: number = 0;
  @State selectedNewCount: number = 0;

  // AI辅助参考：豆包 App, 2026-04，参考 AppStorage 概念解释；
  // globalRefreshSignal 时间戳信令方案为项目组结合实际实现。
  @StorageProp('globalRefreshSignal') @Watch('onSignalChange') refreshSignal: number = 0;

  aboutToAppear() {
    this.refreshData();
  }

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
      const savedMode = await prefs.get('planMode', 'standard') as string;
      this.planMode = resolveMode(savedMode);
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

      const rawRecords = await LocalDataService.listRecords(context, userId > 0 ? userId : 0);

      const today = new Date();
      const todayStr = `${today.getFullYear()}-${String(today.getMonth() + 1).padStart(2, '0')}-${String(today.getDate()).padStart(2, '0')}`;

      const todayRecords = rawRecords.filter(item => {
        return item.date.includes(todayStr) || item.date.startsWith(todayStr);
      });

      this.learnedCount = todayRecords.length;
      const goal = this.dailyGoal > 0 ? this.dailyGoal : 20;
      this.progressValue = Math.min((this.learnedCount / goal) * 100, 100);

      await this.updatePlanSummary(this.convertRecords(rawRecords));
    } catch (e) {
      console.error('获取进度失败:', JSON.stringify(e));
    }
  }

  private async updatePlanSummary(records: StudyRecordLite[]) {
    try {
      const wordsResult = await LocalDataService.getWords(getContext(this));

      const plan = generateDailyPlan(wordsResult, records, {
        dailyGoal: this.dailyGoal,
        mode: this.planMode
      });

      this.reviewDueCount = plan.reviewDueCount;
      this.selectedReviewCount = plan.selectedReviewCount;
      this.selectedNewCount = plan.selectedNewCount;
    } catch (e) {
      this.reviewDueCount = 0;
      this.selectedReviewCount = 0;
      this.selectedNewCount = 0;
    }
  }

  private convertRecords(rawRecords: LocalStudyRecord[]): StudyRecordLite[] {
    const list: StudyRecordLite[] = [];
    rawRecords.forEach((item: LocalStudyRecord) => {
      const model = new StudyRecordLiteModel();
      model.wordId = item.wordId || '';
      model.date = item.date || '';
      model.result = item.result === 'correct' ? 'correct' : 'wrong';
      model.timeSpent = Number(item.timeSpent) || 0;
      list.push(model as StudyRecordLite);
    });
    return list;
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
              .color(this.getModeColor())
              .style({ strokeWidth: 10 })

            Text(`已学习 ${this.learnedCount}/${this.dailyGoal} 个单词`)
              .fontSize(12).fontColor('#999').margin({ top: 8 })

            Row() {
              Text(`新词 ${this.selectedNewCount} · 复习 ${this.selectedReviewCount}`)
                .fontSize(12)
                .fontColor('#666')
              Blank()
              Text(`${this.getModeLabel()}模式`)
                .fontSize(12)
                .fontColor('#007AFF')
            }
            .width('100%')
            .margin({ top: 10 })

            Text(`待复习池 ${this.reviewDueCount} 词（艾宾浩斯调度）`)
              .fontSize(11)
              .fontColor('#999')
              .margin({ top: 6 })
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

  private getModeLabel(): string {
    if (this.planMode === 'sprint') {
      return '冲刺计策';
    }
    if (this.planMode === 'light') {
      return '轻量计策';
    }
    return '标准计策';
  }

  private getModeColor(): string {
    if (this.planMode === 'sprint') {
      return '#FF9800';
    }
    if (this.planMode === 'light') {
      return '#4CAF50';
    }
    return '#007AFF';
  }
}
