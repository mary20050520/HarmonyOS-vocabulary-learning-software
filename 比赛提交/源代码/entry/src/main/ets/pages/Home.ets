import router from '@ohos.router';
import promptAction from '@ohos.promptAction';
import { preferences } from '@kit.ArkData';
import { fileIo } from '@kit.CoreFileKit';
import { LocalDataService } from '../common/LocalDataService';

interface BannerInfo {
  id: number;
  title: string;
  subtitle: string;
}

@Component
export struct HomeTab {
  @State username: string = '用户';
  @State studyGoal: number = 20;
  @State searchKeyword: string = '';
  @State planMode: string = 'standard';
  @State learnedCount: number = 0;
  @State progressPercent: number = 0;
  // AI辅助参考：豆包 App, 2026-04，参考 AppStorage 概念解释；
  // globalRefreshSignal 时间戳信令方案为项目组结合实际实现。
  @StorageProp('globalRefreshSignal') @Watch('onSignalChange') refreshSignal: number = 0;

  private banners: BannerInfo[] = [
    { id: 1, title: '巧计英语', subtitle: '以计算代替死记，艾宾浩斯智能调度' },
    { id: 2, title: '三模式计策', subtitle: '标准·冲刺·轻量，切换学习节奏' },
    { id: 3, title: '全场景流转', subtitle: '碎片时间高效利用，随时随地背单词' }
  ];

  private bannerImages: Resource[] = [
    $r('app.media.banner1'),
    $r('app.media.banner2'),
    $r('app.media.banner3')
  ];

  aboutToAppear() {
    this.loadUserInfo();
    this.loadPlanSettings();
    this.loadTodayProgress();
  }

  onSignalChange() {
    this.loadPlanSettings();
    this.loadTodayProgress();
  }

  private getTodayStr(): string {
    const now = new Date();
    const y = now.getFullYear();
    const m = String(now.getMonth() + 1).padStart(2, '0');
    const d = String(now.getDate()).padStart(2, '0');
    return `${y}-${m}-${d}`;
  }

  private async loadUserInfo() {
    try {
      const prefs = await preferences.getPreferences(getContext(this), 'user_prefs');
      this.username = await prefs.get('username', '用户') as string;
    } catch (e) {}
  }

  private async loadPlanSettings() {
    try {
      const prefs = await preferences.getPreferences(getContext(this), 'user_prefs');
      this.studyGoal = await prefs.get('dailyGoal', 20) as number;
      this.planMode = await prefs.get('planMode', 'standard') as string;
    } catch (e) {}
  }

  private async loadTodayProgress() {
    try {
      let userId = 0;
      const ctx = getContext(this);
      const fp = ctx.filesDir + '/user_info.json';
      if (fileIo.accessSync(fp)) {
        const content = fileIo.readTextSync(fp);
        if (content) {
          const userInfo = JSON.parse(content) as Record<string, number>;
          userId = userInfo['userId'] ?? 0;
        }
      }
      const raw = await LocalDataService.listRecords(ctx, userId);
      const today = this.getTodayStr();
      const count = raw.filter(r => r.date && r.date.startsWith(today)).length;
      this.learnedCount = count;
      const g = this.studyGoal > 0 ? this.studyGoal : 20;
      this.progressPercent = Math.min(Math.round((count / g) * 100), 100);
    } catch (e) {
    }
  }

  private handleSearch() {
    if (!this.searchKeyword.trim()) {
      promptAction.showToast({ message: '请输入单词' });
      return;
    }
    router.pushUrl({
      url: 'pages/WordLibrary',
      params: { keyword: this.searchKeyword }
    });
  }

  build() {
    Column() {
      // 顶部搜索栏
      Row() {
        Search({ value: this.searchKeyword, placeholder: '' })
          .width('100%')
          .height(44)
          .backgroundColor('#F5F5F5')
          .placeholderColor('#999')
          .searchButton('搜索')
          .onSubmit((value: string) => {
            this.searchKeyword = value;
            this.handleSearch();
          })
          .onChange((value: string) => {
            this.searchKeyword = value;
          })
          .borderRadius(22)
      }
      .padding({ left: 16, right: 16, top: 12, bottom: 12 })
      .backgroundColor(Color.White)
      .shadow({ radius: 3, color: '#05000000', offsetY: 1 })

      Scroll() {
        Column({ space: 24 }) {
          Row() {
            Column({ space: 4 }) {
              Text(`Hi, ${this.username}`)
                .fontSize(26).fontWeight(FontWeight.Bold).fontColor('#333')
              Text('今天也要加油背单词哦！')
                .fontSize(14).fontColor('#999')
            }.alignItems(HorizontalAlign.Start)
          }
          .width('100%').padding({ left: 20, top: 10 })

          Swiper() {
            ForEach(this.banners, (item: BannerInfo, index: number) => {
              Stack({ alignContent: Alignment.BottomStart }) {
                Image(this.bannerImages[index]).width('100%').height('100%').borderRadius(16).objectFit(ImageFit.Cover)
                Column()
                  .width('100%').height('100%').borderRadius(16)
                  .linearGradient({ angle: 180, colors: [['#00000000', 0.3], ['#66000000', 1.0]] })

                Column() {
                  Text(item.title).fontSize(20).fontColor(Color.White).fontWeight(FontWeight.Bold)
                  Text(item.subtitle).fontSize(12).fontColor('#EEE').margin({ top: 4 })
                }.padding(20).width('100%').alignItems(HorizontalAlign.Start)
              }.padding({ left: 20, right: 20 })
            })
          }
          .autoPlay(true).height(160).indicator(true)

          Stack() {
            Image($r('app.media.app1'))
              .width(100).height(100).opacity(0.05).position({ x: '70%', y: -10 })

            Column() {
              Row() {
                Image($r('app.media.app_icon')).width(24).height(24).margin({ right: 8 })
                Text('每日目标').fontSize(18).fontWeight(FontWeight.Bold)
                Blank()
                Text(`${this.studyGoal} 词`).fontSize(24).fontWeight(FontWeight.Bold).fontColor('#007AFF')
              }.width('100%').margin({ bottom: 20 })

              Slider({
                value: this.studyGoal,
                min: 10,
                max: 100,
                step: 5,
                style: SliderStyle.InSet
              })
                .trackColor('#E5E5E5')
                .selectedColor('#007AFF')
                .showSteps(true)
                .onChange(async (value: number) => {
                  this.studyGoal = value;
                  try {
                    const prefs = await preferences.getPreferences(getContext(this), 'user_prefs');
                    await prefs.put('dailyGoal', value);
                    await prefs.flush();
                  } catch (e) {}

                })

              Text('拖动调整计划，积少成多！').fontSize(12).fontColor('#999').margin({ top: 12 })

              Row({ space: 8 }) {
                this.ModeChip('标准', 'standard')
                this.ModeChip('冲刺', 'sprint')
                this.ModeChip('轻量', 'light')
              }.width('100%').margin({ top: 8 })
            }
            .padding(20)
          }
          .width('90%')
          .backgroundColor(Color.White)
          .borderRadius(20)
          .shadow({ radius: 15, color: '#08000000', offsetY: 5 })

          Column() {
            Row() {
              Text('每日单词').fontSize(14).fontColor('#007AFF').fontWeight(FontWeight.Bold)
              Blank()
              Text(this.getTodayStr()).fontSize(12).fontColor('#999')
            }.width('100%').margin({ bottom: 10 })

            Row() {
              Text(`${this.learnedCount}`).fontSize(40).fontWeight(FontWeight.Bold).fontColor('#333')
              Text(` / ${this.studyGoal}`).fontSize(20).fontColor('#999')
              Blank()
              Text(`${this.progressPercent}%`).fontSize(24).fontWeight(FontWeight.Bold).fontColor('#007AFF')
            }.width('100%').margin({ bottom: 12 })

            Progress({ value: this.learnedCount, total: this.studyGoal > 0 ? this.studyGoal : 1, type: ProgressType.Linear })
              .color(this.progressPercent >= 100 ? '#4CAF50' : '#007AFF')
              .backgroundColor('#E8E8E8')
              .height(8)

            Row() {
              Text(this.progressPercent >= 100 ? '今日目标达成！' : `还需学习 ${Math.max(0, this.studyGoal - this.learnedCount)} 个单词`)
                .fontSize(12)
                .fontColor(this.progressPercent >= 100 ? '#4CAF50' : '#999')
                .margin({ top: 8 })
              Blank()
              Text(`· ${this.getModeLabel()}模式`).fontSize(11).fontColor('#666')
            }.width('100%')
          }
          .width('90%')
          .padding(20)
          .backgroundColor(Color.White)
          .borderRadius(20)
          .shadow({ radius: 15, color: '#08000000', offsetY: 5 })

          Column({ space: 12 }) {
            Text('常用功能').fontSize(18).fontWeight(FontWeight.Bold).width('90%')

            Grid() {
              GridItem() { this.FeatureItem('📚', '单词学习', 'pages/WordLearning', '#E3F2FD') }
              GridItem() { this.FeatureItem('📖', '单词库', 'pages/WordLibrary', '#E8F5E9') }
              GridItem() { this.FeatureItem('📊', '学习记录', 'pages/StudyRecords', '#FFF3E0') }
              GridItem() { this.FeatureItem('⚙️', '设置', 'pages/Settings', '#F3E5F5') }
            }
            .columnsTemplate('1fr 1fr')
            .rowsGap(12).columnsGap(12)
            .padding({ left: 20, right: 20, bottom: 40 })
            .height(240)
          }
        }
      }
      .layoutWeight(1)
      .scrollBar(BarState.Off)
    }
    .height('100%').backgroundColor('#F7F8FA')
  }

  @Builder FeatureItem(icon: string, title: string, url: string, color: string) {
    Column({ space: 8 }) {
      Text(icon).fontSize(28)
      Text(title).fontSize(14).fontWeight(FontWeight.Medium).fontColor('#333')
    }
    .width('100%').height(100).backgroundColor(color).borderRadius(16)
    .shadow({ radius: 8, color: '#08000000', offsetY: 4 })
    .justifyContent(FlexAlign.Center)
    .onClick(() => {
      router.pushUrl({ url: url }).catch((err: Error) => {
        promptAction.showToast({ message: '该功能正在开发中...' });
      });
    })
  }

  private getModeLabel(): string {
    if (this.planMode === 'sprint') return '冲刺计策';
    if (this.planMode === 'light') return '轻量计策';
    return '标准计策';
  }

  private async setPlanMode(mode: string) {
    this.planMode = mode;
    try {
      const prefs = await preferences.getPreferences(getContext(this), 'user_prefs');
      await prefs.put('planMode', mode);
      await prefs.flush();
      // AI辅助参考：豆包 App, 2026-04，参考 AppStorage 概念解释；
      // globalRefreshSignal 时间戳信令方案为项目组结合实际实现。
      AppStorage.setOrCreate('globalRefreshSignal', Date.now());
    } catch (e) {}
  }

  @Builder
  ModeChip(label: string, mode: string) {
    Button(label)
      .layoutWeight(1)
      .height(32)
      .fontSize(12)
      .borderRadius(16)
      .fontColor(this.planMode === mode ? Color.White : '#666')
      .backgroundColor(this.planMode === mode ? '#007AFF' : '#F3F4F6')
      .onClick(() => {
        this.setPlanMode(mode);
      })
  }
}