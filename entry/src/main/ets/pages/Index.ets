import { preferences } from '@kit.ArkData';
import router from '@ohos.router';
import promptAction from '@ohos.promptAction';

@Entry
@Component
struct Index {
  @State username: string = '';
  @State userType: string = '';

  aboutToAppear() {
    this.loadUserInfo();
  }

  private async loadUserInfo() {
    try {
      const userPrefs = await preferences.getPreferences(getContext(this), 'user_prefs');
      this.username = (await userPrefs.get('username', '未知用户')) as string;
      this.userType = (await userPrefs.get('userType', '普通用户')) as string;
    } catch (error) {
      console.error('读取用户信息失败:', error);
      this.showToast('读取用户信息失败');
    }
  }

  private async handleLogout() {
    try {
      const userPrefs = await preferences.getPreferences(getContext(this), 'user_prefs');
      await userPrefs.clear();
      await userPrefs.flush();
      router.replaceUrl({ url: 'pages/Login' }).catch(() => {
      });
      this.showToast('登出成功');
    } catch (error) {
      console.error('登出失败:', error);
      this.showToast('登出失败');
    }
  }

  private navigateToNews() {
    router.pushUrl({ url: 'pages/News' })
      .catch((error: Error) => {
        console.error('跳转巧计英语页面失败:', error);
        this.showToast('跳转巧计英语页面失败，请重试');
      });
  }

  private showToast(message: string) {
    try {
      promptAction.showToast({ message, duration: 2000 });
    } catch (error) {
    }
  }

  build() {
    Column({ space: 40 }) {
      Text('欢迎回来！')
        .fontSize(28)
        .fontWeight(FontWeight.Bold)
        .margin({ top: 150 })

      Column({ space: 16 }) {
        Text(`用户名: ${this.username}`)
          .fontSize(20)
          .fontColor('#333')
        Text(`用户类型: ${this.userType}`)
          .fontSize(20)
          .fontColor('#333')
      }

      Button('进入巧计英语App')
        .width(220)
        .height(50)
        .backgroundColor('#007AFF')
        .fontColor('white')
        .fontSize(16)
        .borderRadius(8)
        .onClick(() => {
          this.navigateToNews();
        })

      Button('登出')
        .width(220)
        .height(50)
        .backgroundColor('#FF3B30')
        .fontColor('white')
        .fontSize(16)
        .borderRadius(8)
        .onClick(() => {
          this.handleLogout();
        })
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#f5f5f5')
    .alignItems(HorizontalAlign.Center)
  }
}
