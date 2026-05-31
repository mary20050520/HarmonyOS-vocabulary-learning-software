import { http } from '@kit.NetworkKit';
import { AppConfig } from './AppConfig';

export interface ClsUser {
  id: number;
  name: string;
  password: string;
  type: string;
}

export interface ClsResponse<T = void> {
  statusCode: number;
  message: string;
  data?: T;
}

export interface RegisterRequest {
  username: string;
  password: string;
  email: string;
}

export interface ResetPasswordRequest {
  username: string;
  newPassword: string;
}

export class WebApiAuthService {

  static async login(username: string, password: string): Promise<ClsResponse<ClsUser>> {
    return new Promise((resolve, reject) => {
      const httpRequest = http.createHttp();
      const url =
        `${AppConfig.BASE_URL}/Users/Login?username=${encodeURIComponent(username)}&password=${encodeURIComponent(password)}`;

      httpRequest.request(url, {
        method: http.RequestMethod.GET,
        connectTimeout: 8000,
        readTimeout: 8000
      })
        .then(response => {
          try {
            const json = JSON.parse(response.result as string) as ClsResponse<ClsUser>;
            resolve(json);
          } catch (_) {
            reject(new Error("解析服务器响应失败"));
          }
        })
        .catch(() => {
          reject(new Error("网络连接错误"));
        })
        .finally(() => httpRequest.destroy());
    });
  }

  static async register(username: string, password: string, email: string): Promise<ClsResponse> {
    return new Promise((resolve, reject) => {
      const httpRequest = http.createHttp();
      const url = `${AppConfig.BASE_URL}/Users/Register`;

      const body: RegisterRequest = { username, password, email };

      httpRequest.request(url, {
        method: http.RequestMethod.POST,
        header: { 'Content-Type': 'application/json' },
        extraData: JSON.stringify(body),
        connectTimeout: 8000,
        readTimeout: 8000
      })
        .then(response => {
          try {
            const json = JSON.parse(response.result as string) as ClsResponse;
            resolve(json);
          } catch (_) {
            reject(new Error("解析服务器响应失败"));
          }
        })
        .catch(() => {
          reject(new Error("网络错误，请稍后再试"));
        })
        .finally(() => httpRequest.destroy());
    });
  }

  static async resetPassword(username: string, newPassword: string): Promise<ClsResponse> {
    return new Promise((resolve, reject) => {
      const httpRequest = http.createHttp();
      const url = `${AppConfig.BASE_URL}/Users/ResetPassword`;

      const body: ResetPasswordRequest = { username, newPassword };

      httpRequest.request(url, {
        method: http.RequestMethod.POST,
        header: { 'Content-Type': 'application/json' },
        extraData: JSON.stringify(body),
        connectTimeout: 8000,
        readTimeout: 8000
      })
        .then(response => {
          try {
            const json = JSON.parse(response.result as string) as ClsResponse;
            resolve(json);
          } catch (_) {
            reject(new Error("解析服务器响应失败"));
          }
        })
        .catch(() => {
          reject(new Error("网络错误，请稍后再试"));
        })
        .finally(() => httpRequest.destroy());
    });
  }

  static async getUserInfo(userId: number): Promise<ClsResponse<ClsUser>> {
    return new Promise((resolve, reject) => {
      const httpRequest = http.createHttp();
      const url = `${AppConfig.BASE_URL}/Users/${userId}`;

      httpRequest.request(url, {
        method: http.RequestMethod.GET,
        connectTimeout: 8000,
        readTimeout: 8000
      })
        .then(response => {
          try {
            const json = JSON.parse(response.result as string) as ClsResponse<ClsUser>;
            resolve(json);
          } catch (_) {
            reject(new Error("解析服务器响应失败"));
          }
        })
        .catch(() => {
          reject(new Error("网络连接错误"));
        })
        .finally(() => httpRequest.destroy());
    });
  }

  static async updateUserInfo(userId: number, data: Partial<RegisterRequest>): Promise<ClsResponse> {
    return new Promise((resolve, reject) => {
      const httpRequest = http.createHttp();
      const url = `${AppConfig.BASE_URL}/Users/${userId}`;

      httpRequest.request(url, {
        method: http.RequestMethod.PUT,
        header: { 'Content-Type': 'application/json' },
        extraData: JSON.stringify(data),
        connectTimeout: 8000,
        readTimeout: 8000
      })
        .then(response => {
          try {
            const json = JSON.parse(response.result as string) as ClsResponse;
            resolve(json);
          } catch (_) {
            reject(new Error("解析服务器响应失败"));
          }
        })
        .catch(() => {
          reject(new Error("网络错误，请稍后再试"));
        })
        .finally(() => httpRequest.destroy());
    });
  }
}
