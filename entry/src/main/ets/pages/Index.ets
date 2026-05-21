import { preferences } from '@kit.ArkData';
import router from '@ohos.router';
import promptAction from '@ohos.promptAction';

@Entry
@Component
struct Index {
  @State username: string = ''; // 用户名（从本地存储读取）
  @State userType: string = ''; // 用户类型（从本地存储读取）

  // 页面加载时读取本地存储的用户信息
  aboutToAppear() {
    this.loadUserInfo();
  }

  // 读取本地存储的用户信息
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

  // 登出按钮点击事件（清空本地存储，跳回登录页）
  private async handleLogout() {
    try {
      const userPrefs = await preferences.getPreferences(getContext(this), 'user_prefs');
      await userPrefs.clear();
      await userPrefs.flush();
      router.replaceUrl({ url: 'pages/Login' }).catch(() => {
        // TODO: Implement error handling.
      });
      this.showToast('登出成功');
    } catch (error) {
      console.error('登出失败:', error);
      this.showToast('登出失败');
    }
  }

  // 跳转到图书馆管理页面
  private navigateToNews() {
    router.pushUrl({ url: 'pages/News' })
      .catch((error: Error) => {
        console.error('跳转图巧记英语页面失败:', error);
        this.showToast('跳转巧记英语页面失败，请重试');
      });
  }

  // 显示提示框
  private showToast(message: string) {
    try {
      promptAction.showToast({ message, duration: 2000 });
    } catch (error) {
      // TODO: Implement error handling.
    }
  }

  // 主页布局
  build() {
    Column({ space: 40 }) {
      // 欢迎语
      Text('欢迎回来！')
        .fontSize(28)
        .fontWeight(FontWeight.Bold)
        .margin({ top: 150 })

      // 显示用户信息（用户名+用户类型）
      Column({ space: 16 }) {
        Text(`用户名: ${this.username}`)
          .fontSize(20)
          .fontColor('#333')
        Text(`用户类型: ${this.userType}`)
          .fontSize(20)
          .fontColor('#333')
      }

      // 进入新闻页面按钮
      Button('进入巧记英语app')
        .width(220)
        .height(50)
        .backgroundColor('#007AFF')
        .fontColor('white')
        .fontSize(16)
        .borderRadius(8)
        .onClick(() => {
          this.navigateToNews();
        })

      // 登出按钮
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
    .alignItems(HorizontalAlign.Center) // 所有子组件水平居中
  }
}