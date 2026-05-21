import router from '@ohos.router';
import promptAction from '@ohos.promptAction';
import { preferences } from '@kit.ArkData';
import { photoAccessHelper } from '@kit.MediaLibraryKit'; // 图片选择器
import { fileIo } from '@kit.CoreFileKit'; // 文件操作
import { image } from '@kit.ImageKit';

// MineTab.ets

@Component
export struct MineTab {
  // 【修改】使用 StorageLink 双向绑定，默认值为 '用户'
  @StorageLink('currentUsername') username: string = '用户';
  @StorageLink('currentSignature') signature: string = '这个人很懒，什么都没写';

  @State userType: string = '普通用户';
  @State avatarUri: string = '';

  aboutToAppear() {
    this.loadUserInfo();
  }

  private async loadUserInfo() {
    try {
      const prefs = await preferences.getPreferences(getContext(this), 'user_prefs');
      // 初始化时读取一次
      const name = await prefs.get('username', '用户') as string;
      const sig = await prefs.get('signature', '这个人很懒，什么都没写') as string;

      // 同步到全局状态
      AppStorage.setOrCreate('currentUsername', name);
      AppStorage.setOrCreate('currentSignature', sig);

      this.userType = await prefs.get('userType', '普通用户') as string;
      this.avatarUri = await prefs.get('avatarUri', '') as string;
    } catch (e) {}
  }

  // --- 核心功能：选择并保存头像 ---
  private async pickAvatar() {
    try {
      const PhotoSelectOptions = new photoAccessHelper.PhotoSelectOptions();
      PhotoSelectOptions.MIMEType = photoAccessHelper.PhotoViewMIMETypes.IMAGE_TYPE;
      PhotoSelectOptions.maxSelectNumber = 1;

      const photoViewPicker = new photoAccessHelper.PhotoViewPicker();
      const photoSelectResult = await photoViewPicker.select(PhotoSelectOptions);

      if (photoSelectResult.photoUris.length > 0) {
        const sourceUri = photoSelectResult.photoUris[0];

        // 关键步骤：将图片复制到沙箱，否则重启APP后无法访问
        const context = getContext(this);
        const fileType = 'png'; // 简单假设，或者从URI解析
        const fileName = `avatar_${Date.now()}.${fileType}`;
        const targetPath = context.filesDir + '/' + fileName;

        // 打开源文件和目标文件
        const srcFile = await fileIo.open(sourceUri, fileIo.OpenMode.READ_ONLY);
        const dstFile = await fileIo.open(targetPath, fileIo.OpenMode.READ_WRITE | fileIo.OpenMode.CREATE);

        // 复制内容
        await fileIo.copyFile(srcFile.fd, dstFile.fd);

        // 关闭文件
        fileIo.closeSync(srcFile);
        fileIo.closeSync(dstFile);

        // 保存沙箱路径到 Preferences
        const newUri = 'file://' + targetPath;
        this.avatarUri = newUri;

        const prefs = await preferences.getPreferences(context, 'user_prefs');
        await prefs.put('avatarUri', newUri);
        await prefs.flush();

        promptAction.showToast({ message: '头像更新成功' });
      }
    } catch (error) {
      console.error('更换头像失败:', JSON.stringify(error));
      promptAction.showToast({ message: '更换头像取消或失败' });
    }
  }

  // 注销账户逻辑
  private handleDestroyAccount() {
    promptAction.showDialog({
      title: '警告',
      message: '注销账号将清空所有本地数据（包括收藏和学习记录），且无法恢复。确定继续吗？',
      buttons: [
        { text: '取消', color: '#666666' },
        { text: '确定注销', color: '#FF3B30' }
      ]
    }).then(async (res) => {
      if (res.index === 1) {
        // 清空所有数据
        const context = getContext(this);
        await preferences.deletePreferences(context, 'user_prefs');
        await preferences.deletePreferences(context, 'word_prefs');
        await preferences.deletePreferences(context, 'study_records');
        await preferences.deletePreferences(context, 'user_favorites');

        promptAction.showToast({ message: '账号已注销', duration: 2000 });
        router.replaceUrl({ url: 'pages/Login' });
      }
    });
  }

  build() {
    Column() {
      // 头部用户信息背景
      Stack({ alignContent: Alignment.BottomStart }) {
        Image($r('app.media.app1'))
          .width('100%')
          .height(240)
          .objectFit(ImageFit.Cover)   // Cover = 拉伸/裁剪铺满，常用
          .borderRadius(12)

        Row() {
          // --- 头像区域  ---
          Stack({ alignContent: Alignment.Center }) {
            // 如果有图片URI，显示图片；否则显示首字母
            if (this.avatarUri) {
              Image(this.avatarUri)
                .width(70).height(70).borderRadius(35)
                .objectFit(ImageFit.Cover)
                .border({ width: 2, color: Color.White })
            } else {
              Circle({ width: 70, height: 70 })
                .fill(Color.White)
                .shadow({ radius: 10, color: '#10000000' })

              Text(this.username.substring(0, 1).toUpperCase())
                .fontSize(30)
                .fontWeight(FontWeight.Bold)
                .fontColor('#007AFF')
            }

            Image($r('app.media.camera')) // 这里可以换成相机图标
              .width(20).height(20)
              .position({ x: 50, y: 50 })
              .borderRadius(10)
              .backgroundColor('#FFF')
              .padding(4)
              .fillColor('#999')
          }
          .margin({ right: 20 })
          .onClick(() => {
            this.pickAvatar(); // 点击头像触发选择
          })

          // --- 文字信息 ---
          Column({ space: 6 }) {
            Text(this.username)
              .fontSize(24)
              .fontWeight(FontWeight.Bold)

            Row({ space: 8 }) {
              Text(this.userType)
                .fontSize(10)
                .fontColor('#FFFFFFCC')
                .padding({ left: 6, right: 6, top: 2, bottom: 2 })
                .borderRadius(8)
                .border({ width: 1, color: '#FFFFFF55' })  // 细白色半透明描边
                .backgroundColor('transparent')
            }

            Text(this.signature)
              .fontSize(24)
              .fontColor('#FF000000')
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .width(200)

          }.alignItems(HorizontalAlign.Start)
        }
        .padding({ left: 24, bottom: 50 })
      }

      // 2. 功能列表 (新增了项目)
      List() {
        ListItem() {
          this.MenuItem('📝', '编辑资料', () => { router.pushUrl({ url: 'pages/EditProfilePage' }) })
        }
        ListItem() {
          this.MenuItem('⭐', '我的收藏', () => { router.pushUrl({ url: 'pages/FavoritesPage' }) })
        }
        ListItem() {
          this.MenuItem('⚙️', '设置', () => { router.pushUrl({ url: 'pages/Settings' }) })
        }
        ListItem() {
          this.MenuItem('ℹ️', '关于我们', () => {
            promptAction.showDialog({ title: '关于', message: '巧记英语 v5.2.0\n让英语学习更简单', buttons: [{text:'确定', color:'#007AFF'}] })
          })
        }
        // 注销账号 (红色警告)
        ListItem() {
          Row() {
            Text('⚠️').fontSize(20).margin({ right: 16 })
            Text('注销账号').fontSize(16).fontColor('#FF3B30').layoutWeight(1)
            Text('>').fontSize(14).fontColor('#CCC')
          }
          .width('100%').height(56).padding({ left: 16, right: 16 })
          .onClick(() => this.handleDestroyAccount())
        }
      }
      .width('92%')
      .backgroundColor(Color.White)
      .borderRadius(16)
      .padding({ top: 10, bottom: 10 })
      .shadow({ radius: 10, color: '#05000000', offsetY: 5 })
      .margin({ top: -30 }) // 向上浮动，压住背景

    }
    .width('100%')
    .height('100%')
    .backgroundColor('#F7F8FA')
  }

  @Builder
  MenuItem(icon: string, title: string, action?: () => void) {
    Row() {
      Text(icon).fontSize(20).margin({ right: 16 })
      Text(title).fontSize(16).fontColor('#333').layoutWeight(1)
      Text('>').fontSize(14).fontColor('#CCC')
    }
    .width('100%')
    .height(56)
    .padding({ left: 16, right: 16 })
    .onClick(() => {
      if (action) action();
    })
  }
}