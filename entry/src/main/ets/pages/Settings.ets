import router from '@ohos.router';
import promptAction from '@ohos.promptAction';
import { preferences } from '@kit.ArkData';

@Entry
@Component
struct Settings {
  @State username: string = '';
  @State userType: string = '';
  @State isNotificationEnabled: boolean = true;

  aboutToAppear() {
    this.loadUserInfo();
  }

  private async loadUserInfo() {
    try {
      const prefs = await preferences.getPreferences(getContext(this), 'user_prefs');
      this.username = await prefs.get('username', '用户') as string;
      this.userType = await prefs.get('userType', '普通用户') as string;
    } catch (e) {
      // ignore
    }
  }

  private async handleLogout() {
    try {
      // 1. 清除本地存储的用户信息
      const prefs = await preferences.getPreferences(getContext(this), 'user_prefs');
      await prefs.clear();
      await prefs.flush();

      // 2. 提示并跳转
      promptAction.showToast({ message: '已安全退出', duration: 2000 });

      // 延迟跳转，让用户看清提示
      setTimeout(() => {
        router.replaceUrl({ url: 'pages/Login' });
      }, 500);

    } catch (e) {
      promptAction.showToast({ message: '登出失败，请重试', duration: 2000 });
    }
  }

  build() {
    Column() {
      // --- 1. 顶部导航 ---
      Row() {
        Button() {
          Text('<').fontSize(24).fontWeight(FontWeight.Bold).fontColor('#333')
        }
        .width(40)
        .height(40)
        .type(ButtonType.Normal)
        .backgroundColor(Color.Transparent)
        .onClick(() => router.back())

        Text('设置')
          .fontSize(20)
          .fontWeight(FontWeight.Bold)
          .fontColor('#333')
          .layoutWeight(1)
          .textAlign(TextAlign.Center)
          .margin({ right: 40 })
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 12, bottom: 12 })
      .backgroundColor(Color.White)

      // --- 2. 内容区域 ---
      Scroll() {
        Column({ space: 16 }) {

          // 个人信息卡片
          Row() {
            // 头像占位
            Circle({ width: 60, height: 60 })
              .fill('#E3F2FD')
               .margin({ right: 16 })

            Column({ space: 6 }) {
              Text(this.username)
                .fontSize(20)
                .fontWeight(FontWeight.Bold)
              Text(`账号类型: ${this.userType}`)
                .fontSize(14)
                .fontColor('#999')
            }
            .alignItems(HorizontalAlign.Start)
            .layoutWeight(1)

            // 编辑图标
            Text('✎')
              .fontSize(20)
              .fontColor('#999')
          }
          .width('100%')
          .padding(20)
          .backgroundColor(Color.White)
          .borderRadius(16)

          // 功能列表组 1
          Column() {
            this.SettingItem('账号与安全', true)
            Divider().color('#F5F5F5').strokeWidth(1).padding({left: 16, right: 16})
            this.SettingItem('消息通知', false, true) // 带开关
            Divider().color('#F5F5F5').strokeWidth(1).padding({left: 16, right: 16})
            this.SettingItem('隐私设置', true)
          }
          .backgroundColor(Color.White)
          .borderRadius(16)
          .padding({ top: 8, bottom: 8 })

          // 功能列表组 2
          Column() {
            this.SettingItem('清除缓存', true, false, '12.5MB')
            Divider().color('#F5F5F5').strokeWidth(1).padding({left: 16, right: 16})
            this.SettingItem('关于我们', true)
            Divider().color('#F5F5F5').strokeWidth(1).padding({left: 16, right: 16})
            this.SettingItem('检查更新', true, false, 'v1.0.0')
          }
          .backgroundColor(Color.White)
          .borderRadius(16)
          .padding({ top: 8, bottom: 8 })

          // 退出按钮
          Button('退出登录')
            .width('100%')
            .height(50)
            .fontSize(16)
            .fontColor('#FF3B30')
            .backgroundColor(Color.White)
            .borderRadius(16)
            .margin({ top: 20 })
            .onClick(() => {
              // 弹出确认框
              promptAction.showDialog({
                title: '提示',
                message: '确定要退出登录吗？',
                buttons: [
                  { text: '取消', color: '#999999' },
                  { text: '确定', color: '#FF3B30' }
                ]
              }).then(res => {
                if (res.index === 1) {
                  this.handleLogout();
                }
              })
            })

        }
        .padding(16)
      }
      .layoutWeight(1)
      .align(Alignment.Top)
      .scrollBar(BarState.Off)

    }
    .width('100%')
    .height('100%')
    .backgroundColor('#F7F8FA')
  }

  // 自定义设置项组件
  @Builder
  SettingItem(title: string, showArrow: boolean = false, isToggle: boolean = false, rightText: string = '') {
    Row() {
      Text(title)
        .fontSize(16)
        .fontColor('#333')
        .layoutWeight(1)

      if (rightText) {
        Text(rightText)
          .fontSize(14)
          .fontColor('#999')
          .margin({ right: 8 })
      }

      if (isToggle) {
        Toggle({ type: ToggleType.Switch, isOn: this.isNotificationEnabled })
          .selectedColor('#007AFF')
          .onChange((isOn: boolean) => {
            this.isNotificationEnabled = isOn;
            promptAction.showToast({ message: isOn ? '通知已开启' : '通知已关闭' });
          })
      } else if (showArrow) {
        Text('>')
          .fontSize(18)
          .fontColor('#CCC')
      }
    }
    .width('100%')
    .height(56)
    .padding({ left: 16, right: 16 })
    .backgroundColor(Color.White)
    .onClick(() => {
      if (!isToggle) {
        // 点击逻辑，例如清除缓存
        if (title === '清除缓存') {
          promptAction.showToast({ message: '缓存已清除' });
        }
      }
    })
  }
}