import router from '@ohos.router';
import { preferences } from '@kit.ArkData';
import { http } from '@kit.NetworkKit';
import { AppConfig } from '../common/AppConfig';
import { FavoriteManager } from '../common/FavoriteManager';

interface Word { id: string; word: string; definition: string; }
class WordsResponse { statusCode: number = 0; data: Word[] = []; }

@Entry
@Component
struct FavoritesPage {
  @State favWords: Word[] = [];
  @State isLoading: boolean = true;

  aboutToAppear() {
    this.loadFavorites();
  }

  onPageShow() {
    // 每次页面显示都刷新，因为可能在其他地方取消了
    this.loadFavorites();
  }

  private async loadFavorites() {
    this.isLoading = true;
    try {
      // 1. 获取所有单词 (作为字典)
      const httpRequest = http.createHttp();
      const resp = await httpRequest.request(`${AppConfig.BASE_URL}/Words/List`, { method: http.RequestMethod.GET });

      // 2. 获取本地收藏ID
      const favIds = await FavoriteManager.getFavorites(getContext(this));

      if (resp.responseCode === 200) {
        const res = JSON.parse(resp.result as string) as WordsResponse;
        if (res.statusCode === 200 && res.data) {
          // 3. 过滤出已收藏的单词
          this.favWords = res.data.filter(w => favIds.includes(w.id));
        }
      }
    } catch (e) {
    } finally {
      this.isLoading = false;
    }
  }

  // 取消收藏
  private async removeFav(id: string) {
    await FavoriteManager.toggleFavorite(getContext(this), id);
    this.loadFavorites(); // 刷新列表
  }

  build() {
    Column() {
      // 标题
      Row() {
        Button() { Text('<').fontSize(24) }.type(ButtonType.Normal).backgroundColor(Color.Transparent).width(40).onClick(() => router.back())
        Text('我的收藏本').fontSize(20).fontWeight(FontWeight.Bold).layoutWeight(1).textAlign(TextAlign.Center).margin({right:40})
      }.width('100%').padding(12).backgroundColor(Color.White)

      if (this.favWords.length === 0 && !this.isLoading) {
        Column() {
          Image($r('app.media.app_icon')).width(80).height(80).opacity(0.2).margin({bottom:10})
          Text('暂无收藏单词').fontColor('#999')
          Text('在学习时点击右上角 ⭐ 即可收藏').fontSize(12).fontColor('#CCC').margin({top:5})
        }.width('100%').height('80%').justifyContent(FlexAlign.Center)
      } else {
        List({ space: 10 }) {
          ForEach(this.favWords, (w: Word) => {
            ListItem() {
              Row() {
                Column({ space: 5 }) {
                  Text(w.word).fontSize(18).fontWeight(FontWeight.Bold).fontColor('#333')
                  Text(w.definition).fontSize(14).fontColor('#666').maxLines(1).textOverflow({overflow:TextOverflow.Ellipsis})
                }.layoutWeight(1).alignItems(HorizontalAlign.Start)

                // 取消按钮
                Button('移除').fontSize(12).height(28).backgroundColor('#FFEBEE').fontColor('#FF3B30')
                  .onClick(() => this.removeFav(w.id))
              }
              .width('100%').padding(16).backgroundColor(Color.White).borderRadius(12)
            }
          })
        }.width('100%').layoutWeight(1).padding(12)
      }
    }.width('100%').height('100%').backgroundColor('#F7F8FA')
  }
}