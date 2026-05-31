import router from '@ohos.router';
import promptAction from '@ohos.promptAction';
import { LocalDataService } from '../common/LocalDataService';
import { PronunciationPlayer } from '../common/PronunciationPlayer';

interface Word {
  id: string;
  word: string;
  definition: string;
}

@Entry
@Component
struct ListeningPage {
  @State allWords: Word[] = []; // 所有单词库
  @State currentWord: Word | null = null; // 当前正确答案
  @State options: Word[] = []; // 4个选项
  @State selectedIndex: number = -1; // 用户选中的索引
  @State isAnswered: boolean = false; // 是否已作答
  @State isCorrect: boolean = false; // 是否答对
  @State score: number = 0; // 得分
  @State roundCount: number = 1; // 当前轮数

  aboutToAppear() {
    this.loadData();
  }

  private async loadData() {
    try {
      const words = await LocalDataService.getWords(getContext(this));
      this.allWords = words as Word[];
      if (this.allWords.length >= 4) {
        this.nextQuestion();
      } else {
        promptAction.showToast({ message: '单词库数量不足以进行听力训练' });
      }
    } catch (e) {
      promptAction.showToast({ message: '加载失败，请检查词库状态' });
    }
  }

  private nextQuestion() {
    if (this.allWords.length < 4) return;

    this.isAnswered = false;
    this.selectedIndex = -1;
    this.isCorrect = false;

    const correctIndex = Math.floor(Math.random() * this.allWords.length);
    this.currentWord = this.allWords[correctIndex];

    const optsMap = new Map<string, Word>();
    optsMap.set(this.currentWord.id, this.currentWord);
    while (optsMap.size < 4) {
      const randomIdx = Math.floor(Math.random() * this.allWords.length);
      const w = this.allWords[randomIdx];
      if (w.id !== this.currentWord.id) {
        optsMap.set(w.id, w);
      }
    }

    const optsArr: Word[] = [];
    optsMap.forEach((v: Word) => optsArr.push(v));
    this.options = optsArr.sort(() => Math.random() - 0.5);

    this.playAudio();
  }

  private async playAudio() {
    if (!this.currentWord) return;
    await PronunciationPlayer.play(this.currentWord.word, getContext(this));
  }

  private handleSelect(index: number) {
    if (this.isAnswered) return;

    this.isAnswered = true;
    this.selectedIndex = index;
    const selectedWord = this.options[index];

    if (selectedWord.id === this.currentWord?.id) {
      this.isCorrect = true;
      this.score += 10;
      promptAction.showToast({ message: 'Bingo! 回答正确 ✅' });
    } else {
      this.isCorrect = false;
      promptAction.showToast({ message: 'Oops! 回答错误 ❌' });
    }

    // 1.5秒后自动下一题
    setTimeout(() => {
      this.roundCount++;
      this.nextQuestion();
    }, 1500);
  }

  build() {
    Column() {
      // 顶部导航
      Row() {
        Button() { Text('<').fontSize(24).fontWeight(FontWeight.Bold) }
        .type(ButtonType.Normal).backgroundColor(Color.Transparent).width(40)
        .onClick(() => router.back())

        Text('听力训练').fontSize(20).fontWeight(FontWeight.Bold).layoutWeight(1).textAlign(TextAlign.Center)

        Text(`得分: ${this.score}`).fontSize(16).fontColor('#007AFF').fontWeight(FontWeight.Bold)
      }.width('100%').padding(12).backgroundColor(Color.White)

      if (this.currentWord) {
        Column({ space: 40 }) {
          // 进度指示
          Text(`第 ${this.roundCount} 题`).fontSize(14).fontColor('#999').margin({ top: 20 })

          // 大喇叭区域
          Button() {
            Column({ space: 10 }) {
              Image($r('app.media.play_icon'))
                .width(60).height(60).opacity(0.8)
              Text('点击播放发音').fontSize(14).fontColor('#666')
            }
          }
          .type(ButtonType.Normal)
          .backgroundColor(Color.White)
          .width(160).height(160)
          .borderRadius(80) // 圆形
          .shadow({ radius: 20, color: '#007AFF33', offsetY: 10 })
          .onClick(() => this.playAudio())

          // 选项区域
          Column({ space: 16 }) {
            ForEach(this.options, (item: Word, index: number) => {
              Button() {
                Row() {
                  // 选项序号 A/B/C/D
                  Text(String.fromCharCode(65 + index) + '.')
                    .fontSize(18).fontWeight(FontWeight.Bold).fontColor('#666').margin({ right: 12 })

                  // 单词文本
                  Text(item.word)
                    .fontSize(18).fontColor('#333')
                }.width('100%').justifyContent(FlexAlign.Start).padding({ left: 20 })
              }
              .width('90%')
              .height(60)
              .backgroundColor(this.getOptionColor(index)) // 动态变色
              .borderRadius(12)
              .shadow({ radius: 5, color: '#05000000', offsetY: 2 })
              .onClick(() => this.handleSelect(index))
            })
          }
          .width('100%')
        }
        .width('100%').height('100%')
      } else {
        LoadingProgress().width(50).height(50).margin({ top: 100 })
      }
    }
    .width('100%').height('100%').backgroundColor('#F7F8FA')
  }

  // 动态计算选项颜色
  getOptionColor(index: number): string {
    if (!this.isAnswered) return '#FFFFFF'; // 未作答时白色

    // 如果选了这一项
    if (index === this.selectedIndex) {
      // 答对了显示绿，答错了显示红
      return this.isCorrect ? '#E8F5E9' : '#FFEBEE';
    }

    // 如果答错了，把正确答案标绿提示用户
    if (!this.isCorrect && this.options[index].id === this.currentWord?.id) {
      return '#E8F5E9';
    }

    return '#FFFFFF';
  }
}
