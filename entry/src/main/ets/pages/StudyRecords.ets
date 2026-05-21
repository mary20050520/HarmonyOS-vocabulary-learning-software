import { preferences } from '@kit.ArkData';
import router from '@ohos.router';
import promptAction from '@ohos.promptAction';
import { http } from '@kit.NetworkKit';
import { fileIo } from '@kit.CoreFileKit';
import { AppConfig } from '../common/AppConfig';
import { BusinessError } from '@kit.BasicServicesKit'; // 引入 BusinessError 以处理 catch

// --- 1. 定义本地存储结构接口 (修复类型错误的关键) ---
interface LocalUserCache {
  userId: number;
}

// --- 数据模型 ---
interface StudyRecord { wordId: string; date: string; result: 'correct' | 'wrong'; timeSpent: number; }
interface Word { id: string; word: string; definition: string; }
class RecentRecordItem { word: string = ''; definition: string = ''; result: string = ''; timeSpent: number = 0; date: string = ''; }
class RecordsResponse { statusCode: number = 0; message: string = ''; data: StudyRecord[] = []; }
class WordsResponse { statusCode: number = 0; message: string = ''; data: Word[] = []; }

@Entry
@Component
struct StudyRecords {
  @State studyRecords: StudyRecord[] = [];
  @State words: Word[] = [];
  @State recentRecords: RecentRecordItem[] = [];
  @State currentDate: string = '';

  aboutToAppear() {
    const now = new Date();
    this.currentDate = `${now.getFullYear()}年${now.getMonth() + 1}月${now.getDate()}日`;
    this.loadDataFromServer();
  }

  private async loadDataFromServer() {
    try {
      let userId = 0;
      try {
        const context = getContext(this);
        const filePath = context.filesDir + '/user_info.json';
        if (fileIo.accessSync(filePath)) {
          const content = fileIo.readTextSync(filePath);
          if (content) {
            // --- 修复点：显式指定类型 ---
            const userInfo = JSON.parse(content) as LocalUserCache;
            userId = userInfo.userId || 0;
          }
        }
      } catch (e) {
        // 显式处理错误类型
        console.error("读取用户信息失败", JSON.stringify(e));
      }

      if (userId === 0) {
        return;
      }

      await this.fetchWords();

      const httpRequest = http.createHttp();
      const url = `${AppConfig.BASE_URL}/Records/List?userId=${userId}`;
      const resp = await httpRequest.request(url, { method: http.RequestMethod.GET });

      if (resp.responseCode === 200) {
        // --- 修复点：显式指定类型 ---
        const result = JSON.parse(resp.result as string) as RecordsResponse;
        if (result.statusCode === 200) {
          this.studyRecords = result.data;
          this.processRecords();
        }
      }
    } catch (e) {
      promptAction.showToast({ message: '数据加载失败，请检查网络' });
    }
  }

  private async fetchWords() {
    try {
      const httpRequest = http.createHttp();
      const resp = await httpRequest.request(`${AppConfig.BASE_URL}/Words/List`);
      if (resp.responseCode === 200) {
        // --- 修复点：显式指定类型 ---
        const res = JSON.parse(resp.result as string) as WordsResponse;
        this.words = res.data || [];
      }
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
}