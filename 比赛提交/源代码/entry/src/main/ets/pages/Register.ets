import router from '@ohos.router';
import promptAction from '@ohos.promptAction';
import { fileIo } from '@kit.CoreFileKit';
import { preferences } from '@kit.ArkData';
import { LocalAuthService } from '../common/LocalAuthService';

// ============================================================
// 当前使用 LocalAuthService 本地认证（默认启用）
// 如需切回 .NET 8 Web API 认证，请参见：
//   ../common/WebApiAuthService.ts
// ============================================================

interface LocalUserCache {
  userId?: number;
  username?: string;     // 当前尝试登录或注册的用户名
  userType?: string;
  savedUsername?: string; // 记住我的用户名
  savedPassword?: string;
  rememberMe?: boolean;
}

@Entry
@Component
struct Register {
  @State username: string = '';
  @State password: string = '';
  @State confirm: string = '';
  @State email: string = '';
  @State isLoading: boolean = false;

  private readonly FILE_NAME = 'user_info.json';

  private showToast(msg: string) {
    promptAction.showToast({ message: msg, duration: 2000 });
  }

  /**
   * 注册成功后，更新本地 JSON 文件 和 Preferences
    */
  private saveRegisterUsername(username: string) {
    try {
      const context = getContext(this);
      const filePath = context.filesDir + '/' + this.FILE_NAME;
      let cacheData: LocalUserCache = {};

      if (fileIo.accessSync(filePath)) {
        const content = fileIo.readTextSync(filePath);
        if (content) {
          cacheData = JSON.parse(content);
        }
      }

      cacheData.savedUsername = username;
      cacheData.savedPassword = '';
      cacheData.rememberMe = false;

      const file = fileIo.openSync(filePath, fileIo.OpenMode.READ_WRITE | fileIo.OpenMode.CREATE | fileIo.OpenMode.TRUNC);
      fileIo.writeSync(file.fd, JSON.stringify(cacheData));
      fileIo.closeSync(file);

      preferences.getPreferences(context, 'user_prefs').then(prefs => {
        prefs.put('username', username);
        prefs.put('signature', '这个人很懒，什么都没写');
        prefs.flush();

        AppStorage.setOrCreate('currentUsername', username);
        AppStorage.setOrCreate('currentSignature', '这个人很懒，什么都没写');

      }).catch((err: Error) => {
        console.error('Preferences 保存失败:', JSON.stringify(err));
      });

    } catch (e) {
      console.error("保存注册信息失败:", JSON.stringify(e));
    }
  }

  private async handleRegister(): Promise<void>  {
    const username = this.username.trim();
    const email = this.email.trim();

    if (!username) return this.showToast("请输入用户名");
    if (!email.includes("@")) return this.showToast("邮箱格式不正确");
    if (this.password.length < 5) return this.showToast("密码至少5位");
    if (this.password !== this.confirm) return this.showToast("两次输入的密码不一致");

    this.isLoading = true;

    try {
      await LocalAuthService.register(getContext(this), username, this.password, email);
      this.saveRegisterUsername(username);
      this.showToast("注册成功，请登录");
      setTimeout(() => router.back(), 1200);

    } catch (error) {
      this.showToast(error instanceof Error ? error.message : "注册失败");
    } finally {
      this.isLoading = false;
    }
  }

  // ============================================================
  // .NET 8 Web API 认证方式（备用，当前未使用）
  // 见 common/WebApiAuthService.ts 完整实现
  //
  // import { http } from '@kit.NetworkKit';
  // import { AppConfig } from '../common/AppConfig';
  //
  // interface RegisterRequest {
  //   username: string;
  //   password: string;
  //   email: string;
  // }
  //
  // interface ClsResponse {
  //   statusCode: number;
  //   message: string;
  // }
  //
  // private async registerRequest(data: RegisterRequest): Promise<ClsResponse> {
  //   return new Promise((resolve, reject) => {
  //     const httpRequest = http.createHttp();
  //     const url = `${AppConfig.BASE_URL}/Users/Register`;
  //
  //     httpRequest.request(url, {
  //       method: http.RequestMethod.POST,
  //       header: { 'Content-Type': 'application/json' },
  //       extraData: JSON.stringify(data),
  //     })
  //       .then(res => resolve(JSON.parse(res.result as string)))
  //       .catch(() => reject(new Error("网络错误，请稍后再试")))
  //       .finally(() => httpRequest.destroy());
  //   });
  // }
  // ============================================================

  build() {
    Column({ space: 20 }) {
      TextInput({ placeholder: "用户名", text: this.username })
        .width('100%')
        .height(48)
        .enabled(!this.isLoading)
        .onChange(v => this.username = v);

      TextInput({ placeholder: "邮箱", text: this.email })
        .width('100%')
        .height(48)
        .enabled(!this.isLoading)
        .onChange(v => this.email = v);

      TextInput({ placeholder: "密码", text: this.password })
        .width('100%')
        .height(48)
        .type(InputType.Password)
        .enabled(!this.isLoading)
        .onChange(v => this.password = v);

      TextInput({ placeholder: "确认密码", text: this.confirm })
        .width('100%')
        .height(48)
        .type(InputType.Password)
        .enabled(!this.isLoading)
        .onChange(v => this.confirm = v);

      Button(this.isLoading ? '注册中...' : '注册')
        .width('100%')
        .height(48)
        .enabled(!this.isLoading)
        .onClick(() => this.handleRegister());
    }
    .width('100%')
    .height('100%')
    .justifyContent(FlexAlign.Center)
    .padding(20)
  }
}
