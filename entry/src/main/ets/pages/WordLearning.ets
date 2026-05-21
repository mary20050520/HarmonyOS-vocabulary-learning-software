import router from '@ohos.router';
import promptAction from '@ohos.promptAction';
import { http } from '@kit.NetworkKit';
import { preferences } from '@kit.ArkData';
import { fileIo } from '@kit.CoreFileKit';
import { media } from '@kit.MediaKit';
import { AppConfig } from '../common/AppConfig';
import { FavoriteManager } from '../common/FavoriteManager';

// --- 1. 定义本地存储结构接口 ---
interface LocalUserCache {
  userId: number;
}

interface Word {
  id: string;
  word: string;
  phonetic: string;
  definition: string;
  example: string;
}

class SubmitData {
  userId: number = 0;
  wordId: string = '';
  result: string = '';
  timeSpent: number = 0;
}

class ApiResponse {
  statusCode: number = 0;
  message: string = '';
  data: Word[] = [];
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

  aboutToAppear() {
    this.loadUserId();
    this.fetchWords();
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
          // --- 修复点：显式指定类型 ---
          const userInfo = JSON.parse(content) as LocalUserCache;
          this.currentUserId = userInfo.userId || 0;
        }
      }
      console.info("WordLearning 页面获取到用户ID: " + this.currentUserId);
    } catch (e) {
      console.error("WordLearning 读取用户ID失败", JSON.stringify(e));
    }
  }

  private fetchWords() {
    const httpRequest = http.createHttp();
    httpRequest.request(`${AppConfig.BASE_URL}/Words/List`, {
      method: http.RequestMethod.GET,
      expectDataType: http.HttpDataType.STRING
    }).then((resp) => {
      if (resp.responseCode === 200) {
        // --- 修复点：显式指定类型 ---
        const result = JSON.parse(resp.result as string) as ApiResponse;
        if (result.statusCode === 200) {
          this.words = result.data;
          this.checkFavorite();
        }
      }
    }).catch(() => {
      try {
        promptAction.showToast({ message: '加载单词失败' });
      } catch (error) {}
    });
  }

  private submitRecord(result: 'correct' | 'wrong') {
    if (this.currentUserId === 0) {
      console.warn("未登录，无法提交学习记录");
      return;
    }
    const httpRequest = http.createHttp();
    const currentWord = this.getCurrentWord();

    let postData = new SubmitData();
    postData.userId = this.currentUserId;
    postData.wordId = currentWord.id;
    postData.result = result;
    postData.timeSpent = 10;

    httpRequest.request(`${AppConfig.BASE_URL}/Records/Submit`, {
      method: http.RequestMethod.POST,
      header: { 'Content-Type': 'application/json' },
      extraData: postData
    }).catch(() => {});
  }

  private getProgress(): number {
    if (this.words.length === 0) return 0;
    return ((this.currentIndex + 1) / this.words.length) * 100;
  }

  private getCurrentWord(): Word {
    if (this.words.length === 0) {
      return { id: '0', word: 'Loading...', phonetic: '', definition: '', example: '' };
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
        try {
          promptAction.showDialog({
            title: '🎉 学习完成',
            message: '本次计划已完成，是否重新开始？',
            buttons: [
              { text: '返回主页', color: '#666666' },
              { text: '再来一轮', color: '#007AFF' }
            ]
          }).then((resp) => {
            if (resp.index === 0) {
              router.back();
            } else {
              this.currentIndex = 0;
              this.resetCardState();
              this.checkFavorite();
            }
          });
        } catch (e) {
          this.currentIndex = 0;
          this.resetCardState();
        }
      } else {
        this.currentIndex++;
        this.resetCardState();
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

  private avPlayer?: media.AVPlayer;
  private async playPronunciation(word: string) {
    if (!word) return;
    try {
      if (this.avPlayer) await this.avPlayer.release();
      this.avPlayer = await media.createAVPlayer();
      this.avPlayer.on('stateChange', (state) => {
        if (state === 'initialized') this.avPlayer?.prepare();
        else if (state === 'prepared') this.avPlayer?.play();
      });
      const url = `https://dict.youdao.com/dictvoice?audio=${word}&type=2`;
      this.avPlayer.url = url;
    } catch (e) {
      promptAction.showToast({ message: '发音播放失败', duration: 1500 });
    }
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
          Text(`进度：${this.currentIndex + 1} / ${this.words.length}`).fontSize(14).fontColor('#999')
          Text(`${this.getProgress().toFixed(0)}%`).fontSize(14).fontColor('#007AFF').fontWeight(FontWeight.Bold)
        }.width('100%').justifyContent(FlexAlign.SpaceBetween)
        Progress({ value: this.currentIndex + 1, total: this.words.length, type: ProgressType.Linear })
          .color('#007AFF').backgroundColor('#E5E5E5').height(8)
      }.padding({ left: 24, right: 24, bottom: 20 })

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
    .width('100%').height('100%').backgroundColor('#F7F8FA')
  }
}