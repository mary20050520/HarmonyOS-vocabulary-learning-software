import router from '@ohos.router';
import promptAction from '@ohos.promptAction';
import { preferences } from '@kit.ArkData';
import { LocalDataService } from '../common/LocalDataService';

interface DialogResult {
  index: number;
}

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
    }
  }

  private async handleResetProgress() {
    try {
      const res = await promptAction.showDialog({
        title: '重置学习进度',
        message: '将清空所有学习记录、掌握度与每日进度（词库不受影响）。确认重置？',
        buttons: [
          { text: '取消', color: '#999999' },
          { text: '确认重置', color: '#FF3B30' }
        ]
      });
      if (res.index !== 1) {
        return;
      }

      const ctx = getContext(this);

      const rp = await preferences.getPreferences(ctx, 'study_records');
      await rp.put('records', '[]');
      await rp.flush();

      const wp = await preferences.getPreferences(ctx, 'word_prefs');
      await wp.put('word_mastery', '{}');
      await wp.flush();

      const up = await preferences.getPreferences(ctx, 'user_prefs');
      await up.put('daily_date', '');
      await up.put('daily_word_ids', '[]');
      await up.put('daily_index', 0);
      await up.flush();

      // AI辅助参考：豆包 App, 2026-04，参考 AppStorage 概念解释；
      // globalRefreshSignal 时间戳信令方案为项目组结合实际实现。
      AppStorage.setOrCreate('globalRefreshSignal', Date.now());
      promptAction.showToast({ message: '学习进度已重置' });
    } catch (e) {
      promptAction.showToast({ message: '重置失败' });
    }
  }

  private async handleLogout() {
    try {
      const prefs = await preferences.getPreferences(getContext(this), 'user_prefs');
      await prefs.clear();
      await prefs.flush();

      promptAction.showToast({ message: '已安全退出', duration: 2000 });

      setTimeout(() => {
        router.replaceUrl({ url: 'pages/Login' });
      }, 500);
    } catch (e) {
      promptAction.showToast({ message: '登出失败，请重试', duration: 2000 });
    }
  }

  build() {
    Column() {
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

      Scroll() {
        Column({ space: 16 }) {

          Row() {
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

            Text('✎')
              .fontSize(20)
              .fontColor('#999')
          }
          .width('100%')
          .padding(20)
          .backgroundColor(Color.White)
          .borderRadius(16)

          Column() {
            this.SettingItem('账号与安全', true)
            Divider().color('#F5F5F5').strokeWidth(1).padding({left: 16, right: 16})
            this.SettingItem('消息通知', false, true)
            Divider().color('#F5F5F5').strokeWidth(1).padding({left: 16, right: 16})
            this.SettingItem('隐私设置', true)
          }
          .backgroundColor(Color.White)
          .borderRadius(16)
          .padding({ top: 8, bottom: 8 })

          Column() {
            this.SettingItem('重置学习进度', true)
            Divider().color('#F5F5F5').strokeWidth(1).padding({left: 16, right: 16})
            this.SettingItem('清除缓存', true, false, '12.5MB')
            Divider().color('#F5F5F5').strokeWidth(1).padding({left: 16, right: 16})
            this.SettingItem('关于我们', true)
            Divider().color('#F5F5F5').strokeWidth(1).padding({left: 16, right: 16})
            this.SettingItem('检查更新', true, false, 'v1.0.0')
          }
          .backgroundColor(Color.White)
          .borderRadius(16)
          .padding({ top: 8, bottom: 8 })

          Button('退出登录')
            .width('100%')
            .height(50)
            .fontSize(16)
            .fontColor('#FF3B30')
            .backgroundColor(Color.White)
            .borderRadius(16)
            .margin({ top: 20 })
            .onClick(() => {
              promptAction.showDialog({
                title: '提示',
                message: '确定要退出登录吗？',
                buttons: [
                  { text: '取消', color: '#999999' },
                  { text: '确定', color: '#FF3B30' }
                ]
              }).then((res: Object) => {
                const result = res as DialogResult;
                if (result.index === 1) {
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
        if (title === '清除缓存') {
          promptAction.showToast({ message: '缓存已清除' });
        } else if (title === '重置学习进度') {
          this.handleResetProgress();
        }
      }
    })
  }
}
