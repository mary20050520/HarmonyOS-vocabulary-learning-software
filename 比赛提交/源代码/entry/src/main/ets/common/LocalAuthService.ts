import { preferences } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';

export interface LocalUser {
  userId: number;
  username: string;
  password: string;
  email: string;
  type: string;
}

const PREF_NAME = 'user_prefs';
const USERS_KEY = 'local_users';

export class LocalAuthService {
  private static async loadUsers(context: common.Context): Promise<LocalUser[]> {
    const prefs = await preferences.getPreferences(context, PREF_NAME);
    const raw = await prefs.get(USERS_KEY, '[]') as string;
    return JSON.parse(raw) as LocalUser[];
  }

  private static async saveUsers(context: common.Context, users: LocalUser[]): Promise<void> {
    const prefs = await preferences.getPreferences(context, PREF_NAME);
    await prefs.put(USERS_KEY, JSON.stringify(users));
    await prefs.flush();
  }

  static async register(
    context: common.Context,
    username: string,
    password: string,
    email: string
  ): Promise<LocalUser> {
    const users = await LocalAuthService.loadUsers(context);

    const exists = users.find(u => u.username === username);
    if (exists) {
      throw new Error('用户名已存在');
    }

    const maxId = users.reduce((max, u) => Math.max(max, u.userId), 1000);
    const user: LocalUser = {
      userId: maxId + 1,
      username,
      password,
      email: email || '',
      type: '普通用户'
    };

    users.push(user);
    await LocalAuthService.saveUsers(context, users);

    await preferences.getPreferences(context, PREF_NAME).then(prefs => {
      prefs.put('username', username);
      prefs.put('signature', '这个人很懒，什么都没写');
      prefs.put('userType', '普通用户');
      prefs.flush();
    });

    return user;
  }

  // AI辅助参考：DeepSeek API, 2026-04，参考 HTTP 请求与 JSON 解析写法；
  // 最终 BASE_URL、字段、异常处理和本地会话恢复由人工调试。
  static async login(
    context: common.Context,
    username: string,
    password: string
  ): Promise<LocalUser> {
    const users = await LocalAuthService.loadUsers(context);

    const user = users.find(u => u.username === username && u.password === password);
    if (!user) {
      throw new Error('用户名或密码错误');
    }

    await preferences.getPreferences(context, PREF_NAME).then(prefs => {
      prefs.put('username', user.username);
      prefs.put('userType', user.type);
      prefs.flush();
    });

    return user;
  }

  static async resetPassword(
    context: common.Context,
    username: string,
    newPassword: string
  ): Promise<boolean> {
    const users = await LocalAuthService.loadUsers(context);
    const index = users.findIndex(u => u.username === username);
    if (index < 0) {
      return false;
    }

    users[index].password = newPassword;
    await LocalAuthService.saveUsers(context, users);
    return true;
  }

  static async changePassword(
    context: common.Context,
    username: string,
    oldPassword: string,
    newPassword: string
  ): Promise<void> {
    const users = await LocalAuthService.loadUsers(context);
    const index = users.findIndex(u => u.username === username && u.password === oldPassword);
    if (index < 0) {
      throw new Error('原密码不正确');
    }

    users[index].password = newPassword;
    await LocalAuthService.saveUsers(context, users);
  }
}
