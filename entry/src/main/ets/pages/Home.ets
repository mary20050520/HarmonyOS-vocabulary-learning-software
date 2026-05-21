import router from '@ohos.router';
import { http } from '@kit.NetworkKit';
import promptAction from '@ohos.promptAction';
import { preferences } from '@kit.ArkData';
import { AppConfig } from '../common/AppConfig';

interface BannerInfo {
  id: number;
  title: string;
  subtitle: string;
  imageUrl: string;
}

@Component
export struct HomeTab {
  @State username: string = '用户';
  @State studyGoal: number = 20; // 每日目标
  @State searchKeyword: string = ''; // 搜索关键词

  // 轮播图数据
  private banners: BannerInfo[] = [
    { id: 1, title: '每日晨读', subtitle: '练就地道口语', imageUrl: 'https://images.unsplash.com/photo-1456513080510-7bf3a84b82f8?q=80&w=1000&auto=format&fit=crop' },
    { id: 2, title: '词汇挑战', subtitle: 'PK单词量', imageUrl: 'https://images.unsplash.com/photo-1516321318423-f06f85e504b3?q=80&w=1000&auto=format&fit=crop' },
    { id: 3, title: '新概念', subtitle: '经典教材', imageUrl: 'https://images.unsplash.com/photo-1503676260728-1c00da094a0b?q=80&w=1000&auto=format&fit=crop' }
  ];

  aboutToAppear() {
    this.loadUserInfo();
  }

  private async loadUserInfo() {
    try {
      const prefs = await preferences.getPreferences(getContext(this), 'user_prefs');
      this.username = await prefs.get('username', '用户') as string;
    } catch (e) {}
  }

  // ---搜索跳转 ---
  private handleSearch() {
    if (!this.searchKeyword.trim()) {
      promptAction.showToast({ message: '请输入单词' });
      return;
    }
    // 跳转到单词库，并传递搜索参数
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
          // --- 欢迎区 ---
          Row() {
            Column({ space: 4 }) {
              Text(`Hi, ${this.username} 👋`)
                .fontSize(26).fontWeight(FontWeight.Bold).fontColor('#333')
              Text('今天也要加油背单词哦！')
                .fontSize(14).fontColor('#999')
            }.alignItems(HorizontalAlign.Start)
          }
          .width('100%').padding({ left: 20, top: 10 })

          // --- 轮播图 ---
          Swiper() {
            ForEach(this.banners, (item: BannerInfo) => {
              Stack({ alignContent: Alignment.BottomStart }) {
                Image(item.imageUrl).width('100%').height('100%').borderRadius(16).objectFit(ImageFit.Cover)
                // 渐变遮罩
                Column()
                  .width('100%').height('100%').borderRadius(16)
                  .linearGradient({ angle: 180, colors: [['#00000000', 0.5], ['#CC000000', 1.0]] })

                Column() {
                  Text(item.title).fontSize(20).fontColor(Color.White).fontWeight(FontWeight.Bold)
                  Text(item.subtitle).fontSize(12).fontColor('#EEE').margin({ top: 4 })
                }.padding(20).width('100%').alignItems(HorizontalAlign.Start)
              }.padding({ left: 20, right: 20 })
            })
          }
          .autoPlay(true).height(160).indicator(true)

          // --- 每日目标 ---
          Stack() {
            // 背景装饰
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
            }
            .padding(20)
          }
          .width('90%')
          .backgroundColor(Color.White)
          .borderRadius(20)
          .shadow({ radius: 15, color: '#08000000', offsetY: 5 })

          // --- 每日单词卡片 ---
          Column() {
            Row() {
              Text('Word of the Day').fontSize(12).fontColor('#007AFF').fontWeight(FontWeight.Bold)
              Blank()
              Image($r('app.media.ml_icon')).width(20).height(20).opacity(0.5) // 发音图标占位
            }.width('100%').margin({ bottom: 8 })

            Text('Serendipity').fontSize(32).fontWeight(FontWeight.Bold).fontColor('#333')
            Text('/ˌserənˈdɪpəti/').fontSize(14).fontColor('#666').fontStyle(FontStyle.Italic).margin({ bottom: 12 })

            Divider().color('#F0F0F0').strokeWidth(1).margin({ bottom: 12 })

            Text('n. 意外发现珍奇事物的本领；机缘凑巧。').fontSize(16).fontColor('#555')
          }
          .width('90%')
          .padding(24)
          .backgroundColor(Color.White)
          .borderRadius(20)
          .shadow({ radius: 15, color: '#08000000', offsetY: 5 })

          // --- 常用功能  ---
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

  // 功能入口组件
  @Builder FeatureItem(icon: string, title: string, url: string, color: string) {
    Column() {
      Text(icon).fontSize(32).margin({ bottom: 8 })
      Text(title).fontSize(16).fontWeight(FontWeight.Medium).fontColor('#333')
    }
    .width('100%').height(100).backgroundColor(color).borderRadius(16)
    .justifyContent(FlexAlign.Center)
    .onClick(() => {
      // 核心修复：确保这里能跳转
      router.pushUrl({ url: url }).catch((err: Error) => {
        console.error(`跳转失败: ${err.message}`);
        // 如果页面未注册，提示用户
        promptAction.showToast({ message: '该功能正在开发中...' });
      });
    })
  }
}