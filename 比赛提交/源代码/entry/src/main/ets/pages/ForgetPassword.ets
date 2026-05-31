import router from '@ohos.router';
import promptAction from '@ohos.promptAction';
import { LocalAuthService } from '../common/LocalAuthService';

@Entry
@Component
struct ForgetPassword {
  @State phoneOrEmail: string = '';
  @State verificationCode: string = '';
  @State newPassword: string = '';
  @State confirmPassword: string = '';
  @State isCounting: boolean = false;
  @State countDown: number = 60;
  @State step: number = 1; // 1: 输入手机号/邮箱, 2: 输入验证码, 3: 重置密码

  build() {
    Column({ space: 24 }) {
      this.buildHeader();

      // 根据不同步骤显示不同表单
      if (this.step === 1) {
        this.buildPhoneEmailForm();
      } else if (this.step === 2) {
        this.buildVerificationForm();
      } else {
        this.buildResetPasswordForm();
      }

      this.buildActionButton();
      this.buildBackToLogin();
    }
    .height('100%')
    .width('100%')
    .padding({ left: 32, right: 32, top: 80 })
    .backgroundColor('#F5F5F5');
  }

  @Builder
  buildHeader() {
    Column({ space: 8 }) {
      Text(this.getTitleText())
        .fontSize(28)
        .fontWeight(FontWeight.Bold)
        .fontColor('#333333');

      Text(this.getSubtitleText())
        .fontSize(16)
        .fontColor('#666666');
    }
    .alignItems(HorizontalAlign.Center)
    .margin({ bottom: 40 });
  }

  private getTitleText(): string {
    switch (this.step) {
      case 1: return '忘记密码';
      case 2: return '验证身份';
      case 3: return '重置密码';
      default: return '忘记密码';
    }
  }

  private getSubtitleText(): string {
    switch (this.step) {
      case 1: return '请输入注册的手机号或邮箱';
      case 2: return '验证码已发送，请输入';
      case 3: return '请设置新密码';
      default: return '';
    }
  }

  @Builder
  buildPhoneEmailForm() {
    Column({ space: 16 }) {
      TextInput({ placeholder: '手机号或邮箱' })
        .width('100%')
        .height(48)
        .fontSize(16)
        .backgroundColor('#FFFFFF')
        .borderRadius(8)
        .padding({ left: 16 })
        .onChange((value: string) => {
          this.phoneOrEmail = value;
        });
    }
  }

  @Builder
  buildVerificationForm() {
    Column({ space: 16 }) {
      Row({ space: 12 }) {
        TextInput({ placeholder: '请输入验证码' })
          .width('60%')
          .height(48)
          .fontSize(16)
          .backgroundColor('#FFFFFF')
          .borderRadius(8)
          .padding({ left: 16 })
          .onChange((value: string) => {
            this.verificationCode = value;
          });

        Button(this.isCounting ? `${this.countDown}s后重发` : '获取验证码')
          .width('40%')
          .height(48)
          .fontSize(16)
          .backgroundColor(this.isCounting ? '#CCCCCC' : '#007AFF')
          .borderRadius(8)
          .enabled(!this.isCounting)
          .onClick(() => {
            this.sendVerificationCode();
          });
      }
    }
  }

  @Builder
  buildResetPasswordForm() {
    Column({ space: 16 }) {
      TextInput({ placeholder: '请设置新密码（至少6位）' })
        .width('100%')
        .height(48)
        .fontSize(16)
        .backgroundColor('#FFFFFF')
        .borderRadius(8)
        .padding({ left: 16 })
        .type(InputType.Password)
        .onChange((value: string) => {
          this.newPassword = value;
        });

      TextInput({ placeholder: '请确认新密码' })
        .width('100%')
        .height(48)
        .fontSize(16)
        .backgroundColor('#FFFFFF')
        .borderRadius(8)
        .padding({ left: 16 })
        .type(InputType.Password)
        .onChange((value: string) => {
          this.confirmPassword = value;
        });
    }
  }

  @Builder
  buildActionButton() {
    Button(this.getButtonText())
      .width('100%')
      .height(48)
      .fontSize(16)
      .backgroundColor('#007AFF')
      .borderRadius(8)
      .onClick(() => {
        this.handleAction();
      });
  }

  private getButtonText(): string {
    switch (this.step) {
      case 1: return '下一步';
      case 2: return '验证';
      case 3: return '完成重置';
      default: return '下一步';
    }
  }

  @Builder
  buildBackToLogin() {
    Text('返回登录')
      .fontSize(14)
      .fontColor('#007AFF')
      .margin({ top: 20 })
      .onClick(() => {
        try {
          router.back(); // 返回登录页面
          console.log('成功返回登录页面');
        } catch (err) {
          console.error('返回登录页面失败: ' + JSON.stringify(err));
        }
      });
  }

  // 处理各步骤的动作
  private handleAction() {
    switch (this.step) {
      case 1:
        this.validatePhoneOrEmail();
        break;
      case 2:
        this.validateVerificationCode();
        break;
      case 3:
        this.validateNewPassword();
        break;
    }
  }

  // 验证手机号或邮箱
  private validatePhoneOrEmail() {
    if (!this.phoneOrEmail) {
      promptAction.showToast({
        message: '请输入手机号或邮箱',
        duration: 2000
      });
      return;
    }

    // 简单验证格式
    const isPhone = /^1[3-9]\d{9}$/.test(this.phoneOrEmail);
    const isEmail = /^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(this.phoneOrEmail);

    if (!isPhone && !isEmail) {
      promptAction.showToast({
        message: '请输入有效的手机号或邮箱',
        duration: 2000
      });
      return;
    }

    // 验证通过，进入下一步
    this.step = 2;
    // 自动发送验证码
    this.sendVerificationCode();
  }

  // 发送验证码
  private sendVerificationCode() {
    // 模拟发送验证码
    promptAction.showToast({
      message: `验证码已发送至 ${this.maskPhoneOrEmail()}`,
      duration: 2000
    });

    // 开始倒计时
    this.startCountDown();
  }

  // 手机号/邮箱脱敏显示
  private maskPhoneOrEmail(): string {
    const isPhone = /^1[3-9]\d{9}$/.test(this.phoneOrEmail);
    if (isPhone) {
      const firstPart = this.phoneOrEmail.substring(0, 3);
      const lastPart = this.phoneOrEmail.substring(7);
      return firstPart + '****' + lastPart;
    } else {
      const parts = this.phoneOrEmail.split('@');
      const local = parts[0];
      const domain = parts[1] || '';

      if (local.length > 3) {
        return local.substring(0, 3) + '****@' + domain;
      }
      return local + '****@' + domain;
    }
  }

  // 开始倒计时
  private startCountDown() {
    this.isCounting = true;
    this.countDown = 60;

    const timer = setInterval(() => {
      this.countDown--;
      if (this.countDown <= 0) {
        clearInterval(timer);
        this.isCounting = false;
      }
    }, 1000);
  }

  // 验证验证码
  private validateVerificationCode() {
    if (!this.verificationCode) {
      promptAction.showToast({
        message: '请输入验证码',
        duration: 2000
      });
      return;
    }

    if (this.verificationCode.length !== 6) {
      promptAction.showToast({
        message: '请输入6位验证码',
        duration: 2000
      });
      return;
    }

    // 模拟验证码验证成功
    promptAction.showToast({
      message: '验证成功',
      duration: 2000
    });
    this.step = 3;
  }

  // 验证新密码
  private async validateNewPassword() {
    if (this.newPassword.length < 6) {
      promptAction.showToast({
        message: '密码长度至少为6位',
        duration: 2000
      });
      return;
    }

    if (this.newPassword !== this.confirmPassword) {
      promptAction.showToast({
        message: '两次输入的密码不一致',
        duration: 2000
      });
      return;
    }

    const resetOk = await LocalAuthService.resetPassword(
      getContext(this),
      this.phoneOrEmail,
      this.newPassword
    );

    if (resetOk) {
      promptAction.showToast({
        message: '密码重置成功',
        duration: 2000
      });
    } else {
      promptAction.showToast({
        message: '未找到该用户名，本地密码重置仅支持已注册的本地账号',
        duration: 3000
      });
    }

    // 重置成功后返回登录页
    setTimeout(() => {
      try {
        router.back({ url: 'pages/Login' });
        console.log('密码重置成功，返回登录页面');
      } catch (err) {
        console.error('返回登录页面失败: ' + JSON.stringify(err));
      }
    }, 1500);
  }
}