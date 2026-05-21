import router from '@ohos.router';
import promptAction from '@ohos.promptAction';
import { http } from '@kit.NetworkKit';
// 1. 引入 fileIo
import { fileIo } from '@kit.CoreFileKit';
import { AppConfig } from '../common/AppConfig';
// 2. 引入 Preferences
import { preferences } from '@kit.ArkData';

interface RegisterRequest {
  username: string;
  password: string;
  email: string;
}

interface ClsResponse {
  statusCode: number;
  message: string;
}

// 与 Login 页保持一致的结构接口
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

      // --- A. 更新 JSON 文件 (为了 Login 页面的“记住我”功能) ---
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

      // --- B. 【核心修复】同时更新 Preferences 和 AppStorage ---
      preferences.getPreferences(context, 'user_prefs').then(prefs => {
        // 1. 存入硬盘 (持久化)
        prefs.put('username', username);
        prefs.put('signature', '这个人很懒，什么都没写'); // 顺便重置签名，防止显示上个用户的
        prefs.flush();

        // 2. 【关键一步】更新内存中的全局状态，触发 MineTab 立即刷新
        AppStorage.setOrCreate('currentUsername', username);
        AppStorage.setOrCreate('currentSignature', '这个人很懒，什么都没写');

        console.info('注册成功：已双重同步用户名 (Preferences + AppStorage)');
      }).catch((err: Error) => {
        console.error('Preferences 保存失败:', JSON.stringify(err));
      });

    } catch (e) {
      console.error("保存注册信息失败:", JSON.stringify(e));
    }
  }

  /** 注册网络请求 (保持不变) */
  private async registerRequest(data: RegisterRequest): Promise<ClsResponse> {
    return new Promise((resolve, reject) => {
      const httpRequest = http.createHttp();
      // 这里连接 Visual Studio 后端
      const url = `${AppConfig.BASE_URL}/Users/Register`;

      httpRequest.request(url, {
        method: http.RequestMethod.POST,
        header: { 'Content-Type': 'application/json' },
        extraData: JSON.stringify(data),
      })
        .then(res => resolve(JSON.parse(res.result as string)))
        .catch(() => reject(new Error("网络错误，请稍后再试")))
        .finally(() => httpRequest.destroy());
    });
  }

  private async handleRegister(): Promise<void>  {
    if (!this.username) return this.showToast("请输入用户名");
    if (!this.email.includes("@")) return this.showToast("邮箱格式不正确");
    if (this.password.length < 5) return this.showToast("密码至少5位");
    if (this.password !== this.confirm) return this.showToast("两次输入的密码不一致");

    try {
      const result = await this.registerRequest({
        username: this.username,
        password: this.password,
        email: this.email
      });

      if (result.statusCode === 200) {
        // 注册成功，保存用户名到本地 JSON 和 Preferences
        this.saveRegisterUsername(this.username);

        this.showToast("注册成功，请登录");
        setTimeout(() => router.back(), 1200);
      } else {
        this.showToast(result.message);
      }

    } catch (error) {
      this.showToast(error instanceof Error ? error.message : "注册失败");
    }
  }

  build() {
    Column({ space: 20 }) {
      TextInput({ placeholder: "用户名" })
        .onChange(v => this.username = v);

      TextInput({ placeholder: "邮箱" })
        .onChange(v => this.email = v);

      TextInput({ placeholder: "密码" })
        .type(InputType.Password)
        .onChange(v => this.password = v);

      TextInput({ placeholder: "确认密码" })
        .type(InputType.Password)
        .onChange(v => this.confirm = v);

      Button("注册").onClick(() => this.handleRegister());
    }
    .padding(20)
  }
}