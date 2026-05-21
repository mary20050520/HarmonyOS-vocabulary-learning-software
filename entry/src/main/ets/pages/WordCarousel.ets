import router from '@ohos.router';
import promptAction from '@ohos.promptAction';
import { preferences } from '@kit.ArkData';
import { http } from '@kit.NetworkKit';
import { AppConfig } from '../common/AppConfig';
import { FavoriteManager } from '../common/FavoriteManager';
import { media } from '@kit.MediaKit';

interface Word { id: string; word: string; phonetic?: string; definition: string; example?: string; }
class WordsResponse { statusCode: number = 0; data: Word[] = []; }

@Entry
@Component
struct WordCarousel {
  @State words: Word[] = [];
  @State currentIndex: number = 0;
  @State isLoading: boolean = true;
  @State isFavorite: boolean = false;

  // 1. 引入 Swiper 控制器
  private swiperController: SwiperController = new SwiperController();
  private avPlayer?: media.AVPlayer;

  aboutToAppear() {
    this.loadData();
  }

  private async loadData() {
    try {
      const httpRequest = http.createHttp();
      const resp = await httpRequest.request(`${AppConfig.BASE_URL}/Words/List`, { method: http.RequestMethod.GET });
      if (resp.responseCode === 200) {
        const res = JSON.parse(resp.result as string) as WordsResponse;
        if (res.statusCode === 200) {
          this.words = res.data;
          this.checkFavorite();
        }
      }
    } catch (e) {
    } finally {
      this.isLoading = false;
    }
  }

  private async checkFavorite() {
    if (this.words.length > 0) {
      const w = this.words[this.currentIndex];
      this.isFavorite = await FavoriteManager.isFavorite(getContext(this), w.id);
    }
  }

  private async toggleFav() {
    const w = this.words[this.currentIndex];
    this.isFavorite = await FavoriteManager.toggleFavorite(getContext(this), w.id);
    promptAction.showToast({ message: this.isFavorite ? '已收藏' : '取消收藏' });
  }

  private async playAudio(word: string) {
    try {
      if (this.avPlayer) { await this.avPlayer.release(); }
      this.avPlayer = await media.createAVPlayer();
      this.avPlayer.on('stateChange', (state) => {
        if (state === 'initialized') this.avPlayer?.prepare();
        if (state === 'prepared') this.avPlayer?.play();
      });
      this.avPlayer.url = `https://dict.youdao.com/dictvoice?audio=${word}&type=2`;
    } catch (e) {}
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