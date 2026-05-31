import router from '@ohos.router';
import promptAction from '@ohos.promptAction';
import { fileIo } from '@kit.CoreFileKit';
import { common } from '@kit.AbilityKit';
import { FavoriteManager } from '../common/FavoriteManager';
import { LocalDataService } from '../common/LocalDataService';
import { PronunciationPlayer } from '../common/PronunciationPlayer';

interface Word { id: string; word: string; phonetic?: string; definition: string; example?: string; category?: string; masteryLevel?: number; }
interface LocalUserCache { userId?: number; }

@Entry
@Component
struct WordCarousel {
  @State words: Word[] = [];
  @State currentIndex: number = 0;
  @State isLoading: boolean = true;
  @State isFavorite: boolean = false;

  private swiperController: SwiperController = new SwiperController();

  aboutToAppear() {
    this.loadData();
  }

  private async loadData() {
    try {
      const context = getContext(this);
      const userId = this.loadUserId(context);
      const rawWords = await LocalDataService.getWords(getContext(this)) as Word[];
      const records = await LocalDataService.listRecords(context, userId);
      const reviewedWordIds = new Set<string>();

      records.forEach(item => {
        if (item.wordId && item.wordId.trim().length > 0) {
          reviewedWordIds.add(item.wordId);
        }
      });

      const learnedWords = rawWords.filter(item => reviewedWordIds.has(item.id));
      this.words = this.shuffleWords(learnedWords);
      this.currentIndex = 0;
      if (this.words.length > 0) {
        this.checkFavorite();
        LocalDataService.applyExamplesToWords(getContext(this), this.words).then(() => {
          this.words = this.words.slice();
        });
      }
    } catch (e) {
    } finally {
      this.isLoading = false;
    }
  }

  private loadUserId(context: common.Context): number {
    try {
      const filePath = context.filesDir + '/user_info.json';
      if (!fileIo.accessSync(filePath)) {
        return 0;
      }
      const content = fileIo.readTextSync(filePath);
      if (!content || content.length === 0) {
        return 0;
      }
      const userInfo = JSON.parse(content) as LocalUserCache;
      return userInfo.userId || 0;
    } catch (e) {
      return 0;
    }
  }

  private shuffleWords(list: Word[]): Word[] {
    const arr = list.slice();
    for (let i = arr.length - 1; i > 0; i--) {
      const j = Math.floor(Math.random() * (i + 1));
      const temp = arr[i];
      arr[i] = arr[j];
      arr[j] = temp;
    }
    return arr;
  }

  private async checkFavorite() {
    if (this.words.length > 0) {
      const w = this.words[this.currentIndex];
      this.isFavorite = await FavoriteManager.isFavorite(getContext(this), w.id);
    }
  }

  private async toggleFav() {
    if (this.words.length === 0) {
      return;
    }
    const w = this.words[this.currentIndex];
    this.isFavorite = await FavoriteManager.toggleFavorite(getContext(this), w.id);
    promptAction.showToast({ message: this.isFavorite ? '已收藏' : '取消收藏' });
  }

  private async playAudio(word: string) {
    await PronunciationPlayer.play(word, getContext(this));
  }

  build() {
    Column() {
      // 1. 顶部栏
      Row() {
        Button() { Text('<').fontSize(24) }.type(ButtonType.Normal).backgroundColor(Color.Transparent).width(40).onClick(() => router.back())
        Text('复习模式').fontSize(20).fontWeight(FontWeight.Bold).layoutWeight(1).textAlign(TextAlign.Center)
        Button() {
          Text(this.isFavorite ? '⭐' : '☆').fontSize(28).fontColor(this.isFavorite ? '#FFD700' : '#333')
        }
        .backgroundColor(Color.Transparent)
        .onClick(() => this.toggleFav())
      }
      .width('100%').padding(12)

      if (this.isLoading) {
        LoadingProgress().width(50).height(50).margin({ top: 100 })
      } else if (this.words.length === 0) {
        Column({ space: 12 }) {
          Text('暂无可复习单词')
            .fontSize(22)
            .fontWeight(FontWeight.Bold)
            .fontColor('#333')

          Text('先去"单词学习"完成学习后，这里才会出现复习词。')
            .fontSize(14)
            .fontColor('#999')
            .textAlign(TextAlign.Center)

          Button('去单词学习')
            .height(44)
            .fontColor(Color.White)
            .backgroundColor('#007AFF')
            .borderRadius(14)
            .onClick(() => {
              router.pushUrl({ url: 'pages/WordLearning' });
            })
        }
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
        .padding({ left: 24, right: 24 })
      } else {
        // 2. 卡片轮播 (绑定控制器)
        Swiper(this.swiperController) {
          ForEach(this.words, (w: Word) => {
            Column() {
              // 单词大卡片
              Column({ space: 16 }) {
                Text(w.word)
                  .fontSize(40).fontWeight(FontWeight.Bold).fontColor('#333')

                Row({ space: 10 }) {
                  Text(w.phonetic || '').fontSize(18).fontColor('#666')
                  Image($r('app.media.ml_icon'))
                    .width(20).height(20).opacity(0.6)
                    .onClick(() => this.playAudio(w.word))
                }

                Divider().color('#F0F0F0').strokeWidth(1).width('80%').margin({ top: 20, bottom: 20 })

                Text(w.definition)
                  .fontSize(18).fontColor('#444').textAlign(TextAlign.Center).lineHeight(24)

                if (w.example) {
                  Text(w.example)
                    .fontSize(14).fontColor('#888').fontStyle(FontStyle.Italic)
                    .textAlign(TextAlign.Center).margin({top: 10}).padding({left:20, right:20})
                }
              }
              .width('90%')
              .height('100%')
              .backgroundColor(Color.White)
              .borderRadius(24)
              .shadow({ radius: 20, color: '#10000000', offsetY: 10 })
              .justifyContent(FlexAlign.Center)
            }
            .width('100%').height('100%')
            .padding({ bottom: 20 }) // 留出一点阴影空间
            .justifyContent(FlexAlign.Center)
          })
        }
        .indicator(false) // 隐藏默认指示点，因为我们要用按钮控制
        .loop(false)
        .onChange((index) => {
          this.currentIndex = index;
          this.checkFavorite();
        })
        .layoutWeight(1) // 占满剩余空间

        // 3. 底部翻页按钮 (新增部分)
        Row({ space: 20 }) {
          Button() {
            Row() {
              Text('👈 ').fontSize(18)
              Text('上一个').fontSize(16).fontWeight(FontWeight.Bold).fontColor('#007AFF')
            }
          }
          .backgroundColor('#E3F2FD')
          .height(50)
          .layoutWeight(1)
          .borderRadius(12)
          .onClick(() => {
            this.swiperController.showPrevious();
          })

          Button() {
            Row() {
              Text('下一个').fontSize(16).fontWeight(FontWeight.Bold).fontColor(Color.White)
              Text(' 👉').fontSize(18).fontColor(Color.White)
            }
          }
          .backgroundColor('#007AFF')
          .height(50)
          .layoutWeight(1)
          .borderRadius(12)
          .onClick(() => {
            this.swiperController.showNext();
          })
        }
        .width('100%')
        .padding({ left: 24, right: 24, bottom: 30, top: 10 })
      }
    }
    .width('100%').height('100%').backgroundColor('#F7F8FA')
  }
}
