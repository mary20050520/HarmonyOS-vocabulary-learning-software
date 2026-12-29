import { preferences } from '@kit.ArkData';
import router from '@ohos.router';
import promptAction from '@ohos.promptAction';
import { fileIo } from '@kit.CoreFileKit';
import { LocalDataService } from '../common/LocalDataService';
import { buildMemoryMap, generateDailyPlan, resolveMode, type ReviewMode, type StudyRecordLite } from '../common/ReviewScheduler';

interface LocalUserCache {
  userId: number;
}

interface StudyRecord { wordId: string; date: string; result: 'correct' | 'wrong'; timeSpent: number; }
interface Word { id: string; word: string; definition: string; }
class RecentRecordItem { word: string = ''; definition: string = ''; result: string = ''; timeSpent: number = 0; date: string = ''; }
class RiskScoreItem { wordId: string = ''; score: number = 0; }
class StudyRecordLiteModel {
  wordId: string = '';
  date: string = '';
  result: 'correct' | 'wrong' = 'wrong';
  timeSpent: number = 0;
}

@Entry
@Component
struct StudyRecords {
  @State studyRecords: StudyRecord[] = [];
  @State words: Word[] = [];
  @State recentRecords: RecentRecordItem[] = [];
  @State currentDate: string = '';
  @State dailyGoal: number = 20;
  @State planMode: ReviewMode = 'standard';
  @State todayAccuracy: number = 0;
  @State reviewDueCount: number = 0;
  @State selectedNewCount: number = 0;
  @State selectedReviewCount: number = 0;
  @State highRiskWordsText: string = '暂无';

  aboutToAppear() {
    const now = new Date();
    this.currentDate = `${now.getFullYear()}年${now.getMonth() + 1}月${now.getDate()}日`;
    this.loadDataFromServer();
  }

  private async loadPlanSettings() {
    try {
      const prefs = await preferences.getPreferences(getContext(this), 'user_prefs');
      this.dailyGoal = await prefs.get('dailyGoal', 20) as number;
      const mode = await prefs.get('planMode', 'standard') as string;
      this.planMode = resolveMode(mode);
    } catch (e) {
      this.dailyGoal = 20;
      this.planMode = 'standard';
    }
  }

  private async loadDataFromServer() {
    try {
      await this.loadPlanSettings();

      let userId = 0;
      try {
        const context = getContext(this);
        const filePath = context.filesDir + '/user_info.json';
        if (await fileIo.access(filePath)) {
          const content: string = await fileIo.readText(filePath);
          if (content) {
            const userInfo = JSON.parse(content) as LocalUserCache;
            userId = userInfo.userId || 0;
          }
        }
      } catch (e) {
        console.error("读取用户信息失败", JSON.stringify(e));
      }

      await this.fetchWords();
      const records = await LocalDataService.listRecords(getContext(this), userId);
      this.studyRecords = records as StudyRecord[];
      this.processRecords();
      this.processStrategyInsights();
    } catch (e) {
      promptAction.showToast({ message: '数据加载失败，请检查网络' });
    }
  }

  private async fetchWords() {
    try {
      const words = await LocalDataService.getWords(getContext(this));
      this.words = words as Word[];
    } catch (e) {}
  }

  private processRecords() {
    this.recentRecords = this.studyRecords
      .sort((a, b) => {
        const tA = new Date(a.date.replace(' ', 'T') || 0).getTime();
        const tB = new Date(b.date.replace(' ', 'T') || 0).getTime();
        return tB - tA;
      })
      .slice(0, 50)
      .map(r => {
        const w = this.words.find(word => word.id.toString() === r.wordId.toString());
        const item = new RecentRecordItem();
        item.word = w ? w.word : '未知单词';
        item.definition = w ? w.definition : '';
        item.result = r.result;
        item.timeSpent = r.timeSpent;

        try {
          const dObj = new Date(r.date.replace(' ', 'T'));
          item.date = `${dObj.getMonth() + 1}-${dObj.getDate()} ${dObj.getHours().toString().padStart(2, '0')}:${dObj.getMinutes().toString().padStart(2, '0')}`;
        } catch (e) { item.date = '-'; }

        return item;
      });
  }

  private processStrategyInsights() {
    const recordsLite = this.convertToLiteRecords(this.studyRecords);

    const today = new Date();
    const todayStr = `${today.getFullYear()}-${String(today.getMonth() + 1).padStart(2, '0')}-${String(today.getDate()).padStart(2, '0')}`;
    const todayRecords = recordsLite.filter(item => item.date.includes(todayStr) || item.date.startsWith(todayStr));

    const todayCorrectCount = todayRecords.filter(item => item.result === 'correct').length;
    this.todayAccuracy = todayRecords.length > 0 ? (todayCorrectCount / todayRecords.length) * 100 : 0;

    const plan = generateDailyPlan(this.words, recordsLite, {
      dailyGoal: this.dailyGoal,
      mode: this.planMode
    });
    this.reviewDueCount = plan.reviewDueCount;
    this.selectedNewCount = plan.selectedNewCount;
    this.selectedReviewCount = plan.selectedReviewCount;

    const memoryMap = buildMemoryMap(this.words, recordsLite, this.planMode);
    const wordMap = new Map<string, Word>();
    this.words.forEach(item => wordMap.set(item.id, item));

    const nowTs = Date.now();
    const riskListRaw = Array.from(memoryMap.values())
      .filter(state => state.reviewCount > 0)
      .map(state => {
        const overdueMinutes = state.nextReviewAt ? Math.max(0, (nowTs - state.nextReviewAt.getTime()) / (60 * 1000)) : 0;
        const wrongRate = state.reviewCount > 0 ? state.wrongCount / state.reviewCount : 0;
        const speedPenalty = Math.max(0, state.avgTimeSpent - 8);
        const riskScore = overdueMinutes + wrongRate * 100 + speedPenalty;
        const riskItem = new RiskScoreItem();
        riskItem.wordId = state.wordId;
        riskItem.score = riskScore;
        return riskItem;
      })
      .sort((a, b) => b.score - a.score)
      .slice(0, 3);

    const riskWords: string[] = [];
    riskListRaw.forEach(item => {
      const word = wordMap.get(item.wordId);
      if (word && word.word) {
        riskWords.push(word.word);
      }
    });

    this.highRiskWordsText = riskWords.length > 0 ? riskWords.join('、') : '暂无';
  }

  private convertToLiteRecords(records: StudyRecord[]): StudyRecordLite[] {
    const list: StudyRecordLite[] = [];
    records.forEach(item => {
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
      Row() {
        Button() {
          Text('<').fontSize(24).fontColor('#333').fontWeight(FontWeight.Bold)
        }
        .type(ButtonType.Normal)
        .backgroundColor(Color.Transparent)
        .onClick(() => router.back())
        .width(40)
        .height(40)

        Text('学习中心')
          .fontSize(20)
          .fontWeight(FontWeight.Bold)
          .fontColor('#333')
          .layoutWeight(1)
          .textAlign(TextAlign.Center)
          .margin({ right: 40 })
      }
      .width('100%')
      .padding({ top: 12, bottom: 12, left: 16, right: 16 })
      .backgroundColor('#F7F8FA')

      Stack({ alignContent: Alignment.Start }) {
        Row()
          .width('100%')
          .height(120)
          .linearGradient({
            angle: 135,
            colors: [[0x667eea, 0.0], [0x764ba2, 1.0]]
          })
          .borderRadius(16)
          .shadow({ radius: 10, color: 'rgba(118, 75, 162, 0.3)', offsetY: 5 })

        Column({ space: 8 }) {
          Text(this.currentDate)
            .fontSize(14)
            .fontColor('rgba(255,255,255,0.8)')

          Text('坚持就是胜利！')
            .fontSize(24)
            .fontWeight(FontWeight.Bold)
            .fontColor(Color.White)

          Text(`已累计学习 ${this.studyRecords.length} 次`)
            .fontSize(14)
            .fontColor(Color.White)
            .padding({ left: 10, right: 10, top: 4, bottom: 4 })
            .backgroundColor('rgba(255,255,255,0.2)')
            .borderRadius(20)
            .margin({ top: 4 })
        }
        .padding(24)
        .alignItems(HorizontalAlign.Start)
      }
      .width('92%')
      .margin({ top: 10, bottom: 20 })

      Row() {
        Text('学习足迹')
          .fontSize(18)
          .fontWeight(FontWeight.Bold)
          .fontColor('#333')

        Blank()

        Text('最近更新')
          .fontSize(12)
          .fontColor('#999')
      }
      .width('92%')
      .margin({ bottom: 10 })

      Column({ space: 8 }) {
        Row() {
          Text('计策看板').fontSize(16).fontWeight(FontWeight.Bold).fontColor('#333')
          Blank()
          Text(`${this.getModeLabel()}模式`).fontSize(12).fontColor('#007AFF')
        }
        .width('100%')

        Text(`今日正确率 ${this.todayAccuracy.toFixed(0)}%`).fontSize(13).fontColor('#555')
        Text(`今日计划 新词${this.selectedNewCount} · 复习${this.selectedReviewCount}`).fontSize(13).fontColor('#555')
        Text(`待复习池 ${this.reviewDueCount} 词`).fontSize(13).fontColor('#555')
        Text(`高风险词 ${this.highRiskWordsText}`).fontSize(13).fontColor('#555').maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
      }
      .width('92%')
      .padding(14)
      .backgroundColor(Color.White)
      .borderRadius(12)
      .margin({ bottom: 12 })

      List({ space: 10 }) {
        if (this.recentRecords.length === 0) {
          ListItem() {
            Column() {
              Text('暂无学习记录，快去背单词吧~')
                .fontSize(14)
                .fontColor('#999')
                .margin({ top: 50 })
            }.width('100%').alignItems(HorizontalAlign.Center)
          }
        }

        ForEach(this.recentRecords, (r: RecentRecordItem) => {
          ListItem() {
            Row() {
              Column({ space: 6 }) {
                Text(r.word)
                  .fontSize(18)
                  .fontWeight(FontWeight.Bold)
                  .fontColor('#333')

                Text(r.definition)
                  .fontSize(14)
                  .fontColor('#666')
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                  .width('80%')
              }
              .layoutWeight(1)
              .alignItems(HorizontalAlign.Start)

              Column({ space: 6 }) {
                Text(r.result === 'correct' ? '已掌握' : '需复习')
                  .fontSize(12)
                  .fontColor(r.result === 'correct' ? '#4CAF50' : '#FF5252')
                  .backgroundColor(r.result === 'correct' ? 'rgba(76, 175, 80, 0.1)' : 'rgba(255, 82, 82, 0.1)')
                  .padding({ left: 8, right: 8, top: 2, bottom: 2 })
                  .borderRadius(4)

                Text(r.date)
                  .fontSize(10)
                  .fontColor('#AAA')
              }
              .alignItems(HorizontalAlign.End)
            }
            .width('100%')
            .padding(16)
            .backgroundColor(Color.White)
            .borderRadius(12)
          }
        })
      }
      .width('92%')
      .layoutWeight(1)
      .scrollBar(BarState.Off)
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#F7F8FA')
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
}
