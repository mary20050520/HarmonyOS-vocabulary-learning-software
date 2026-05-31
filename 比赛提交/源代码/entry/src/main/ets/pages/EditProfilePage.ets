import router from '@ohos.router';
import promptAction from '@ohos.promptAction';
import { preferences } from '@kit.ArkData';

@Entry
@Component
struct EditProfilePage {
  @State newNickname: string = '';
  @State signature: string = '';

  private showToastSafe(message: string): void {
    try {
      promptAction.showToast({ message });
    } catch (e) {
    }
  }

  aboutToAppear() {
    this.loadCurrentInfo();
  }

  async loadCurrentInfo() {
    try {
      const prefs = await preferences.getPreferences(getContext(this), 'user_prefs');
      this.newNickname = await prefs.get('username', '') as string;
      this.signature = await prefs.get('signature', '') as string;
    } catch (e) {}
  }

  async saveProfile() {
    if (this.newNickname.trim() === '') {
      this.showToastSafe('昵称不能为空');
      return;
    }

    try {
      const prefs = await preferences.getPreferences(getContext(this), 'user_prefs');
      await prefs.put('username', this.newNickname);
      await prefs.put('signature', this.signature);
      await prefs.flush();

      AppStorage.setOrCreate('currentUsername', this.newNickname);
      AppStorage.setOrCreate('currentSignature', this.signature);

      this.showToastSafe('保存成功');
      setTimeout(() => { router.back(); }, 500);
    } catch (e) {
      this.showToastSafe('保存失败');
    }
  }

  build() {
    Column() {
      // 顶部导航
      Row() {
        Button() { Text('<').fontSize(24).fontColor('#333') }
        .type(ButtonType.Normal).backgroundColor(Color.Transparent)
        .onClick(() => router.back())
        Text('编辑资料').fontSize(20).fontWeight(FontWeight.Bold).layoutWeight(1).textAlign(TextAlign.Center)
        Button('保存').fontColor('#007AFF').backgroundColor(Color.Transparent)
          .onClick(() => this.saveProfile())
      }.width('100%').padding(12).backgroundColor(Color.White)

      Column({ space: 20 }) {
        // 昵称输入
        Column({ space: 8 }) {
          Text('昵称').fontSize(14).fontColor('#666')
          TextInput({ text: this.newNickname, placeholder: '请输入昵称' })
            .backgroundColor(Color.White)
            .height(50)
            .borderRadius(12)
            .onChange((val) => this.newNickname = val)
        }.alignItems(HorizontalAlign.Start).width('100%')

        // 签名输入
        Column({ space: 8 }) {
          Text('个性签名').fontSize(14).fontColor('#666')
          TextArea({ text: this.signature, placeholder: '介绍一下自己吧...' })
            .backgroundColor(Color.White)
            .height(100)
            .borderRadius(12)
            .onChange((val) => this.signature = val)
        }.alignItems(HorizontalAlign.Start).width('100%')

      }.padding(20)

    }.width('100%').height('100%').backgroundColor('#F7F8FA')
  }
}
