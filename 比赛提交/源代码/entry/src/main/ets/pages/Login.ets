import promptAction from '@ohos.promptAction';
import { fileIo } from '@kit.CoreFileKit';
import router from '@ohos.router';
import { preferences } from '@kit.ArkData';
import { BusinessError } from '@kit.BasicServicesKit';
import { LocalAuthService } from '../common/LocalAuthService';

// ============================================================
// 当前使用 LocalAuthService 本地认证（默认启用）
// 如需切回 .NET 8 Web API 认证，请参见：
//   ../common/WebApiAuthService.ts
// ============================================================

interface ClsUser {
  id: number;
  name: string;
  password: string;
  type: string;
}

interface LocalUserCache {
  userId?: number;
  username?: string;
  userType?: string;
  savedUsername?: string;
  savedPassword?: string;
  rememberMe?: boolean;
}

@Entry
@Component
struct Login {
  @State username: string = '';
  @State password: string = '';
  @State rememberMe: boolean = false;
  @State isLoading: boolean = false;

  private readonly FILE_NAME = 'user_info.json';

  private showToast(message: string): void {
    try {
      promptAction.showToast({ message: message, duration: 2000 });
    } catch (_) {
      console.error("Toast error");
    }
  }

  async aboutToAppear(): Promise<void> {
    try {
      const context = getContext(this);
      const filePath = context.filesDir + '/' + this.FILE_NAME;

      if (fileIo.accessSync(filePath)) {
        const file = fileIo.openSync(filePath, fileIo.OpenMode.READ_ONLY);
        const content = fileIo.readTextSync(filePath);
        fileIo.closeSync(file);

        if (content) {
          const cache = JSON.parse(content) as LocalUserCache;
          this.username = cache.savedUsername || '';
          this.password = cache.savedPassword || '';
          this.rememberMe = cache.rememberMe || false;

          if (!this.username && cache.username) {
            this.username = cache.username;
          }
        }
      }
    } catch (e) {
      console.error("加载本地登录文件失败:", JSON.stringify(e));
    }
  }

  private async saveLoginInfo(user: ClsUser): Promise<void> {
    try {
      const context = getContext(this);
      const filePath = context.filesDir + '/' + this.FILE_NAME;

      let cacheData: LocalUserCache = {
        userId: user.id,
        username: user.name,
        userType: user.type,
        rememberMe: this.rememberMe
      };

      if (this.rememberMe) {
        cacheData.savedUsername = this.username;
        cacheData.savedPassword = this.password;
      } else {
        cacheData.savedUsername = '';
        cacheData.savedPassword = '';
      }

      const jsonString = JSON.stringify(cacheData);
      const file = fileIo.openSync(filePath, fileIo.OpenMode.READ_WRITE | fileIo.OpenMode.CREATE | fileIo.OpenMode.TRUNC);
      fileIo.writeSync(file.fd, jsonString);
      fileIo.closeSync(file);

      console.info("登录信息已保存到 JSON 文件");
    } catch (e) {
      console.error("保存登录信息失败:", JSON.stringify(e));
    }
  }

  // AI辅助参考：DeepSeek API, 2026-04，参考 HTTP 请求与 JSON 解析写法；
  // 最终 BASE_URL、字段、异常处理和本地会话恢复由人工调试。
  private async localLogin(username: string, password: string): Promise<ClsUser> {
    const context = getContext(this);
    const localUser = await LocalAuthService.login(context, username, password);

    await preferences.getPreferences(context, 'user_prefs').then(prefs => {
      prefs.put('username', localUser.username);
      prefs.put('userType', localUser.type);
      prefs.flush();
    });

    AppStorage.setOrCreate('currentUsername', localUser.username);

    return {
      id: localUser.userId,
      name: localUser.username,
      password: '',
      type: localUser.type
    };
  }

  // ============================================================
  // .NET 8 Web API 认证方式（备用，当前未使用）
  // 见 common/WebApiAuthService.ts 完整实现
  //
  // import { http } from '@kit.NetworkKit';
  // import { AppConfig } from '../common/AppConfig';
  //
  // interface ClsResponse<T> {
  //   statusCode: number;
  //   message: string;
  //   data?: T;
  // }
  //
  // private async loginRequest(username: string, password: string): Promise<ClsResponse<ClsUser>> {
  //   return new Promise((resolve, reject) => {
  //     const httpRequest = http.createHttp();
  //     const url =
  //       `${AppConfig.BASE_URL}/Users/Login?username=${encodeURIComponent(username)}&password=${encodeURIComponent(password)}`;
  //
  //     httpRequest.request(url, {
  //       method: http.RequestMethod.GET,
  //       connectTimeout: 8000,
  //       readTimeout: 8000
  //     })
  //       .then(response => {
  //         try {
  //           const json = JSON.parse(response.result as string) as ClsResponse<ClsUser>;
  //           resolve(json);
  //         } catch (_) {
  //           reject(new Error("解析服务器响应失败"));
  //         }
  //       })
  //       .catch(() => {
  //         reject(new Error("网络连接错误"));
  //       })
  //       .finally(() => httpRequest.destroy());
  //   });
  // }
  // ============================================================

  private async handleLogin(): Promise<void> {
    if (!this.username.trim()) {
      this.showToast("请输入用户名");
      return;
    }
    if (!this.password.trim()) {
      this.showToast("请输入密码");
      return;
    }

    this.isLoading = true;

    try {
      const userData = await this.localLogin(this.username, this.password);

      await this.saveLoginInfo(userData);

      this.showToast("登录成功");
      setTimeout(() => {
        this.navigationToMain();
      }, 1000);

    } catch (error) {
      const errMsg = error instanceof Error ? error.message : "登录异常";
      this.showToast(errMsg);
    } finally {
      this.isLoading = false;
    }
  }

  private navigationToMain(): void {
    router.replaceUrl({ url: 'pages/MainPage' })
      .catch((error: BusinessError) => {
        console.error('跳转主页面失败:', error);
        this.showToast('页面跳转失败，请重试');
      });
  }

  private navigationToRegister(): void {
    router.pushUrl({ url: 'pages/Register' })
      .catch((error: BusinessError) => {
        console.error('注册页跳转失败:', error);
      });
  }

  private navigationToForgetPassword(): void {
    router.pushUrl({ url: 'pages/ForgetPassword' })
      .catch((error: BusinessError) => {
        console.error('忘记密码页跳转失败:', error);
      });
  }

  build() {
    Column({ space: 24 }) {
      this.buildHeader()
      this.buildLoginForm()
      this.buildLoginButton()
      this.buildOtherActions()
    }
    .width('100%')
    .height('100%')
    .padding({ left: 32, right: 32, top: 80 })
    .backgroundColor('#F5F5F5')
  }

  @Builder
  buildHeader() {
    Column({ space: 8 }) {
      Text('欢迎登录')
        .fontSize(28)
        .fontWeight(FontWeight.Bold)
        .fontColor('#333333')

      Text('请输入您的账号信息')
        .fontSize(16)
        .fontColor('#666666')
    }
    .alignItems(HorizontalAlign.Center)
  }

  @Builder
  buildLoginForm() {
    Column({ space: 16 }) {
      this.buildUsernameInput()
      this.buildPasswordInput()
      this.buildRememberMe()
    }
  }

  @Builder
  buildUsernameInput() {
    TextInput({ placeholder: '请输入用户名', text: this.username })
      .width('100%')
      .height(48)
      .fontSize(16)
      .backgroundColor('#FFFFFF')
      .borderRadius(8)
      .enabled(!this.isLoading)
      .onChange((value: string) => {
        this.username = value;
      })
  }

  @Builder
  buildPasswordInput() {
    TextInput({ placeholder: '请输入密码', text: this.password })
      .width('100%')
      .height(48)
      .fontSize(16)
      .backgroundColor('#FFFFFF')
      .borderRadius(8)
      .type(InputType.Password)
      .enabled(!this.isLoading)
      .onChange((value: string) => {
        this.password = value;
      })
  }

  @Builder
  buildRememberMe() {
    Row() {
      Checkbox({ name: 'rememberMe', group: 'checkboxGroup' })
        .select(this.rememberMe)
        .enabled(!this.isLoading)
        .onChange((value: boolean) => {
          this.rememberMe = value;
        })
      Text('记住我')
        .fontSize(14)
        .fontColor('#666666')
        .margin({ left: 8 })
    }
    .alignItems(VerticalAlign.Center)
  }

  @Builder
  buildLoginButton() {
    Button() {
      Row() {
        if (this.isLoading) {
          LoadingProgress()
            .width(20)
            .height(20)
            .color('#FFFFFF')
            .margin({ right: 8 })
        }
        Text(this.isLoading ? '登录中...' : '登录')
          .fontSize(16)
          .fontColor('#FFFFFF')
      }
      .justifyContent(FlexAlign.Center)
    }
    .width('100%')
    .height(48)
    .backgroundColor(this.isLoading ? '#CCE7FF' : '#007AFF')
    .borderRadius(8)
    .enabled(!this.isLoading)
    .onClick(() => {
      this.handleLogin();
    })
  }

  @Builder
  buildOtherActions() {
    Column({ space: 16 }) {
      Row() {
        Text('没有账号？')
          .fontSize(14)
          .fontColor('#666666')
        Text('立即注册')
          .fontSize(14)
          .fontColor('#007AFF')
          .enabled(!this.isLoading)
          .onClick(() => {
            this.navigationToRegister();
          })
      }
      Text('忘记密码？')
        .fontSize(14)
        .fontColor('#007AFF')
        .enabled(!this.isLoading)
        .onClick(() => {
          this.navigationToForgetPassword();
        })

      Text('直接进入主页面')
        .fontSize(14)
        .fontColor('#007AFF')
        .enabled(!this.isLoading)
        .onClick(() => {
          this.navigationToMain();
        })
    }
    .alignItems(HorizontalAlign.Center)
    .margin({ bottom: 40 })
  }
}
