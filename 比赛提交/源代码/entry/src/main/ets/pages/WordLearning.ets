import router from '@ohos.router';
import promptAction from '@ohos.promptAction';
import { preferences } from '@kit.ArkData';
import { fileIo } from '@kit.CoreFileKit';
import { FavoriteManager } from '../common/FavoriteManager';
import { LocalDataService, type LocalStudyRecord } from '../common/LocalDataService';
import { PronunciationPlayer } from '../common/PronunciationPlayer';
import {
  generateDailyPlan,
  resolveMode,
  type ReviewMode,
  type StudyRecordLite
} from '../common/ReviewScheduler';

interface LocalUserCache {
  userId: number;
}

interface Word {
  id: string;
  word: string;
  phonetic: string;
  definition: string;
  example: string;
  category: string;
  masteryLevel: number;
}

class StudyRecordLiteModel {
  wordId: string = '';
  date: string = '';
  result: 'correct' | 'wrong' = 'wrong';
  timeSpent: number = 0;
}

@Entry
@Component
struct WordLearning {
  @State words: Word[] = [];
  @State currentIndex: number = 0;
  @State isRevealed: boolean = false;
  @State cardScale: number = 1;
  @State cardOpacity: number = 1;
  @State currentUserId: number = 0;
  @State isFavorite: boolean = false;
  @State dailyGoal: number = 20;
  @State planMode: ReviewMode = 'standard';
  @State selectedReviewCount: number = 0;
  @State selectedNewCount: number = 0;
  @State reviewDueCount: number = 0;
  @State isLoading: boolean = true;
  @State isEmpty: boolean = false;
  @State isLoadError: boolean = false;
  @State isTodayCompleted: boolean = false;
  @State selectedPack: string = 'all';
  @State packOptions: SelectOption[] = [];

  private roundStartAt: number = 0;

  aboutToAppear() {
    this.initializeData();
  }

  private async initializeData() {
    await this.loadUserId();
    await this.loadPlanConfig();
    await this.fetchWords();
  }

  private async loadPlanConfig() {
    try {
      const prefs = await preferences.getPreferences(getContext(this), 'user_prefs');
      const savedGoal = await prefs.get('dailyGoal', 20) as number;
      const savedMode = await prefs.get('planMode', 'standard') as string;
      const savedPack = await prefs.get('wordPack', 'all') as string;
      this.dailyGoal = savedGoal;
      this.planMode = resolveMode(savedMode);
      this.selectedPack = savedPack;
      this.packOptions = [
        { value: '全部词库' },
        { value: '四级' },
        { value: '六级' },
        { value: '雅思' }
      ];
    } catch (e) {
      this.dailyGoal = 20;
      this.planMode = 'standard';
      this.selectedPack = 'all';
    }
  }

  private async checkFavorite() {
    const currentWord = this.getCurrentWord();
    if (currentWord.id !== '0') {
      this.isFavorite = await FavoriteManager.isFavorite(getContext(this), currentWord.id);
    }
  }

  private async toggleFavorite() {
    const currentWord = this.getCurrentWord();
    if (currentWord.id !== '0') {
      this.isFavorite = await FavoriteManager.toggleFavorite(getContext(this), currentWord.id);
      promptAction.showToast({ message: this.isFavorite ? '已收藏' : '已取消收藏' });
    }
  }

  private async loadUserId() {
    try {
      const context = getContext(this);
      const filePath = context.filesDir + '/user_info.json';
      if (fileIo.accessSync(filePath)) {
        const content = fileIo.readTextSync(filePath);
        if (content) {
          const userInfo = JSON.parse(content) as LocalUserCache;
          this.currentUserId = userInfo.userId || 0;
        }
      }
      console.log("WordLearning loaded userId: " + this.currentUserId);
    } catch (e) {
      console.error("WordLearning 读取用户ID失败", JSON.stringify(e));
    }
  }

  private getTodayStr(): string {
    const now = new Date();
    const year = now.getFullYear();
    const month = String(now.getMonth() + 1).padStart(2, '0');
    const day = String(now.getDate()).padStart(2, '0');
    return `${year}-${month}-${day}`;
  }

  private async saveDailyProgress(index: number) {
    try {
      const prefs = await preferences.getPreferences(getContext(this), 'user_prefs');
      const wordIds: string[] = [];
      this.words.forEach(w => wordIds.push(w.id));
      await prefs.put('daily_date', this.getTodayStr());
      await prefs.put('daily_word_ids', JSON.stringify(wordIds));
      await prefs.put('daily_index', index);
      await prefs.put('daily_new_cnt', this.selectedNewCount);
      await prefs.put('daily_review_cnt', this.selectedReviewCount);
      await prefs.put('daily_due_cnt', this.reviewDueCount);
      await prefs.flush();
    } catch (e) {
    }
  }

  private async loadDailyProgress(allWords: Word[]): Promise<boolean> {
    try {
      const prefs = await preferences.getPreferences(getContext(this), 'user_prefs');
      const savedDate = await prefs.get('daily_date', '') as string;
      if (savedDate !== this.getTodayStr()) {
        return false;
      }
      const wordIdsRaw = await prefs.get('daily_word_ids', '[]') as string;
      const wordIds: string[] = JSON.parse(wordIdsRaw) as string[];
      if (wordIds.length === 0) {
        return false;
      }

      const wordMap = new Map<string, Word>();
      allWords.forEach(item => wordMap.set(item.id, item));

      const restored: Word[] = [];
      wordIds.forEach(id => {
        const word = wordMap.get(id);
        if (word) {
          restored.push(word);
        }
      });

      if (restored.length === 0) {
        return false;
      }

      this.words = restored;
      this.currentIndex = await prefs.get('daily_index', 0) as number;
      this.selectedNewCount = await prefs.get('daily_new_cnt', 0) as number;
      this.selectedReviewCount = await prefs.get('daily_review_cnt', 0) as number;
      this.reviewDueCount = await prefs.get('daily_due_cnt', 0) as number;

      if (this.currentIndex >= this.words.length) {
        this.isTodayCompleted = true;
      }

      return true;
    } catch (e) {
      return false;
    }
  }

  private async clearDailyProgress() {
    try {
      const prefs = await preferences.getPreferences(getContext(this), 'user_prefs');
      await prefs.put('daily_date', '');
      await prefs.put('daily_word_ids', '[]');
      await prefs.put('daily_index', 0);
      await prefs.flush();
    } catch (e) {
    }
  }

  private async fetchWords() {
    try {
      const context = getContext(this);
      const localWords = await LocalDataService.getWords(context);
      const allWords = localWords as Word[];

      if (allWords.length === 0) {
        this.isEmpty = true;
        this.isLoading = false;
        return;
      }

      const filteredWords = this.selectedPack === 'all'
        ? allWords
        : allWords.filter(w => w.category === this.selectedPack);

      if (filteredWords.length === 0) {
        this.words = [];
        this.isEmpty = true;
        this.isLoading = false;
        return;
      }

      const restored = await this.loadDailyProgress(filteredWords);
      if (restored) {
        if (this.isTodayCompleted) {
          this.words = [];
        }
        this.isEmpty = this.words.length === 0 && !this.isTodayCompleted;
        this.resetCardState();
        this.roundStartAt = Date.now();
        this.checkFavorite();
        this.isLoading = false;
        return;
      }

      let plannedWords: Word[] = [];
      this.selectedReviewCount = 0;
      this.selectedNewCount = 0;
      this.reviewDueCount = 0;

      try {
        const localRecords = await LocalDataService.listRecords(context, this.currentUserId);
        const records = this.convertRecords(localRecords);
        const plan = generateDailyPlan(filteredWords, records, {
          dailyGoal: this.dailyGoal,
          mode: this.planMode
        });

        const wordMap = new Map<string, Word>();
        filteredWords.forEach(item => wordMap.set(item.id, item));

        plan.items.forEach(item => {
          const plannedWord = wordMap.get(item.wordId);
          if (plannedWord) {
            plannedWords.push(plannedWord);
          }
        });

        this.selectedReviewCount = plan.selectedReviewCount;
        this.selectedNewCount = plan.selectedNewCount;
        this.reviewDueCount = plan.reviewDueCount;
      } catch (e) {
      }

      if (plannedWords.length > 0) {
        this.words = plannedWords;
      } else {
        this.words = filteredWords.slice(0, Math.min(this.dailyGoal, filteredWords.length)).map(item => item as Word);
      }

      this.isEmpty = this.words.length === 0;
      this.currentIndex = 0;
      this.resetCardState();
      this.roundStartAt = Date.now();
      this.checkFavorite();
      this.isLoading = false;

      this.saveDailyProgress(0);

      LocalDataService.applyExamplesToWords(context, this.words).then(() => {
        this.words = this.words.slice();
      });
    } catch (e) {
      this.isLoadError = true;
      this.isLoading = false;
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

  private submitRecord(result: 'correct' | 'wrong') {
    const currentWord = this.getCurrentWord();
    const timeSpent = Math.max(1, Math.round((Date.now() - this.roundStartAt) / 1000));

    LocalDataService.submitRecord(getContext(this), this.currentUserId, currentWord.id, result, timeSpent)
      .then(() => {
        LocalDataService.updateWordMastery(getContext(this), currentWord.id, result);
        // AI辅助参考：豆包 App, 2026-04，参考 AppStorage 概念解释；
        // globalRefreshSignal 时间戳信令方案为项目组结合实际实现。
        AppStorage.setOrCreate('globalRefreshSignal', Date.now());
      })
      .catch(() => {});
  }

  private getProgress(): number {
    if (this.words.length === 0) return 0;
    return ((this.currentIndex + 1) / this.words.length) * 100;
  }

  private getCurrentWord(): Word {
    if (this.words.length === 0) {
      return { id: '0', word: 'Loading...', phonetic: '', definition: '', example: '', category: '', masteryLevel: 0 };
    }
    return this.words[this.currentIndex] || this.words[0];
  }

  private handleNext(isKnown: boolean) {
    this.submitRecord(isKnown ? 'correct' : 'wrong');

    animateTo({ duration: 200 }, () => {
      this.cardOpacity = 0;
      this.cardScale = 0.9;
    });

    setTimeout(() => {
      if (this.currentIndex >= this.words.length - 1) {
        this.clearDailyProgress();
        this.isTodayCompleted = true;
        try {
          promptAction.showDialog({
            title: '学习完成',
            message: '今日计划已完成！',
            buttons: [
              { text: '返回主页', color: '#666666' },
              { text: '再学一轮', color: '#007AFF' }
            ]
          }).then((resp) => {
            if (resp.index === 0) {
              router.back();
            } else {
              this.isTodayCompleted = false;
              this.fetchWords();
            }
          });
        } catch (e) {
          this.currentIndex = 0;
          this.resetCardState();
          this.roundStartAt = Date.now();
        }
      } else {
        this.currentIndex++;
        this.saveDailyProgress(this.currentIndex);
        this.resetCardState();
        this.roundStartAt = Date.now();
        this.checkFavorite();
      }
    }, 200);
  }

  private resetCardState() {
    this.isRevealed = false;
    animateTo({ duration: 300 }, () => {
      this.cardOpacity = 1;
      this.cardScale = 1;
    });
  }

  private async playPronunciation(word: string) {
    await PronunciationPlayer.play(word, getContext(this));
  }

  build() {
    Column() {
      Row() {
        Button() { Text('<').fontSize(20).fontWeight(FontWeight.Bold).fontColor('#333') }
        .width(40).height(40).backgroundColor(Color.Transparent)
        .onClick(() => router.back())

        Text('单词特训')
          .fontSize(18).fontWeight(FontWeight.Bold)
          .layoutWeight(1).textAlign(TextAlign.Center)

        Button() {
          Text(this.isFavorite ? '⭐' : '☆')
            .fontSize(28)
            .fontColor(this.isFavorite ? '#FFD700' : '#333')
        }
        .width(40).height(40)
        .backgroundColor(Color.Transparent)
        .onClick(() => this.toggleFavorite())

      }.width('100%').padding({ top: 12, bottom: 12, left: 16, right: 16 })

      Column({ space: 6 }) {
        Row() {
          Text('词库').fontSize(12).fontColor('#999')
          Select(this.packOptions)
            .width(110).height(32)
            .value(this.selectedPack === 'all' ? '全部词库' : this.selectedPack)
            .onSelect(async (_index: number, value: string) => {
              if (value === '全部词库') {
                this.selectedPack = 'all';
              } else {
                this.selectedPack = value;
              }
              const prefs = await preferences.getPreferences(getContext(this), 'user_prefs');
              await prefs.put('wordPack', this.selectedPack);
              await prefs.flush();
              this.clearDailyProgress();
              this.isLoading = true;
              this.fetchWords();
            })
          Blank()
        }.width('100%').padding({ bottom: 4 })

        Row() {
          Text(`进度：${this.words.length === 0 ? 0 : this.currentIndex + 1} / ${this.words.length}`).fontSize(14).fontColor('#999')
          Text(`${this.getProgress().toFixed(0)}%`).fontSize(14).fontColor(this.getModeColor()).fontWeight(FontWeight.Bold)
        }.width('100%').justifyContent(FlexAlign.SpaceBetween)
        Row() {
          Text(`今日计划 ${this.dailyGoal} 词`).fontSize(12).fontColor('#777')
          Text(`新词 ${this.selectedNewCount} · 复习 ${this.selectedReviewCount}`).fontSize(12).fontColor('#777')
        }.width('100%').justifyContent(FlexAlign.SpaceBetween)
        Row() {
          Text(`待复习池 ${this.reviewDueCount} 词`).fontSize(11).fontColor('#999')
          Text(`· ${this.getModeLabel()}模式`).fontSize(11)
            .fontColor(Color.White)
            .backgroundColor(this.getModeColor())
            .padding({ left: 6, right: 6, top: 1, bottom: 1 })
            .borderRadius(4)
        }.width('100%').justifyContent(FlexAlign.Start)
        Text(this.getModeTip()).fontSize(10).fontColor('#BBB')
        Progress({ value: this.currentIndex + 1, total: this.getProgressTotal(), type: ProgressType.Linear })
          .color(this.getModeColor()).backgroundColor('#E5E5E5').height(8)
      }.padding({ left: 24, right: 24, bottom: 20 })

      if (this.isLoading) {
        Column({ space: 12 }) {
          LoadingProgress().width(50).height(50).color('#007AFF')
          Text('正在加载单词...').fontSize(14).fontColor('#999')
        }
        .layoutWeight(1).justifyContent(FlexAlign.Center).width('100%')
      } else if (this.isLoadError) {
        Column({ space: 12 }) {
          Text('😵').fontSize(48)
          Text('单词加载失败').fontSize(18).fontWeight(FontWeight.Bold).fontColor('#333')
          Text('请检查本地词库是否正常').fontSize(14).fontColor('#999')
          Button('重试')
            .height(42).backgroundColor('#007AFF').fontColor(Color.White)
            .padding({ left: 24, right: 24 }).borderRadius(14)
            .onClick(() => {
              this.isLoadError = false;
              this.isEmpty = false;
              this.isLoading = true;
              this.fetchWords();
            })
        }
        .layoutWeight(1).justifyContent(FlexAlign.Center).width('100%')
      } else if (this.isEmpty) {
        Column({ space: 12 }) {
          Text('📭').fontSize(48)
          Text('暂无单词数据').fontSize(18).fontWeight(FontWeight.Bold).fontColor('#333')
          Text('词库中没有可学习的单词，请检查词库').fontSize(14).fontColor('#999')
          Button('重试')
            .height(42).backgroundColor('#007AFF').fontColor(Color.White)
            .padding({ left: 24, right: 24 }).borderRadius(14)
            .onClick(() => {
              this.isEmpty = false;
              this.isLoadError = false;
              this.isLoading = true;
              this.fetchWords();
            })
        }
        .layoutWeight(1).justifyContent(FlexAlign.Center).width('100%')
      } else if (this.isTodayCompleted) {
        Column({ space: 12 }) {
          Text('🎉').fontSize(48)
          Text('今日计划已完成').fontSize(20).fontWeight(FontWeight.Bold).fontColor('#333')
          Text('太棒了！明天再来学习新词吧').fontSize(14).fontColor('#999')
          Row({ space: 12 }) {
            Button('返回主页')
              .height(42).fontColor('#666').backgroundColor('#F3F4F6')
              .padding({ left: 20, right: 20 }).borderRadius(14)
              .onClick(() => router.back())
            Button('再学一轮')
              .height(42).fontColor(Color.White).backgroundColor('#007AFF')
              .padding({ left: 20, right: 20 }).borderRadius(14)
              .onClick(() => {
                this.isTodayCompleted = false;
                this.isLoading = true;
                this.fetchWords();
              })
          }
        }
        .layoutWeight(1).justifyContent(FlexAlign.Center).width('100%')
      } else {
        Stack() {
          Column().width('85%').height('60%').backgroundColor('#EDF2F7').borderRadius(24).offset({ y: 15 }).opacity(0.5)
          Column() {
            Column({ space: 16 }) {
              Text(this.getCurrentWord().word).fontSize(40).fontWeight(FontWeight.Bold).fontColor('#333').textAlign(TextAlign.Center)
              Row({ space: 8 }) {
                Text(this.getCurrentWord().phonetic).fontSize(18).fontColor('#888')
                Button('🔊').fontSize(14).backgroundColor('#F0F0F0').fontColor('#333').height(28)
                  .onClick(() => {
                    this.playPronunciation(this.getCurrentWord().word);
                  })
              }
            }.layoutWeight(1).justifyContent(FlexAlign.Center).width('100%').border({ width: { bottom: 1 }, color: '#F0F0F0', style: BorderStyle.Dashed })

            Column() {
              if (this.isRevealed) {
                Column({ space: 12 }) {
                  Text(this.getCurrentWord().definition).fontSize(18).fontWeight(FontWeight.Medium).fontColor('#333').textAlign(TextAlign.Center).padding({ left: 16, right: 16 })
                  Column() {
                    Text('例句：').fontSize(12).fontColor('#999').alignSelf(ItemAlign.Start)
                    Text(this.getCurrentWord().example).fontSize(14).fontColor('#555').fontStyle(FontStyle.Italic).margin({ top: 4 })
                  }.backgroundColor('#F9F9F9').padding(12).borderRadius(8).width('90%')
                }
              } else {
                Column({ space: 8 }) {
                  Text('👆').fontSize(40).opacity(0.3)
                  Text('点击查看释义').fontSize(14).fontColor('#999')
                }
              }
            }.layoutWeight(1).width('100%').justifyContent(FlexAlign.Center)
          }
          .width('90%').height('60%').backgroundColor(Color.White).borderRadius(24)
          .shadow({ radius: 20, color: '#00000010', offsetY: 10 })
          .scale({ x: this.cardScale, y: this.cardScale }).opacity(this.cardOpacity)
          .onClick(() => {
            if (!this.isRevealed) { animateTo({ duration: 300, curve: Curve.EaseOut }, () => { this.isRevealed = true; }) }
          })
        }.layoutWeight(1).width('100%').alignContent(Alignment.Center)

        Column() {
          if (this.isRevealed) {
            Row({ space: 20 }) {
              Button('忘记了 😭').onClick(() => this.handleNext(false))
                .backgroundColor('#FFECEC').fontColor('#FF3B30').layoutWeight(1).height(56).borderRadius(16).fontSize(16).fontWeight(FontWeight.Bold)
              Button('记住了 😃').onClick(() => this.handleNext(true))
                .backgroundColor('#E8F5E9').fontColor('#4CAF50').layoutWeight(1).height(56).borderRadius(16).fontSize(16).fontWeight(FontWeight.Bold)
            }.padding(24)
          } else {
            Text('想一想这个词的意思...').fontSize(14).fontColor('#AAA').padding(40)
          }
        }.height(120).justifyContent(FlexAlign.Center)
      }
    }
    .width('100%').height('100%').backgroundColor('#F7F8FA')
  }

  private getModeLabel(): string {
    if (this.planMode === 'sprint') {
      return '冲刺';
    }
    if (this.planMode === 'light') {
      return '轻量';
    }
    return '标准';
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

  private getModeTip(): string {
    if (this.planMode === 'sprint') {
      return '高密度冲刺：3min→10min→1h→4h→12h→1.5d';
    }
    if (this.planMode === 'light') {
      return '轻量慢学：10min→30min→2h→8h→1d→3d';
    }
    return '均衡模式：5min→15min→1h→4h→12h→2d';
  }

  private getProgressTotal(): number {
    return this.words.length > 0 ? this.words.length : 1;
  }
}
