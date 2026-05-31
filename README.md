# 巧计英语 (HarmonyOS)

基于 HarmonyOS 5.1 开发的全场景智能英语学习应用。以“计”代“记”，通过艾宾浩斯节奏调度与策略化学习计划，提供新词学习、听力练习、收藏复习、学习记录追踪等完整学习闭环。

## 功能特性

- **单词学习** — 浏览词汇库，查看释义、例句，逐词攻克
- **单词轮播** — 自动轮播展示单词，利用碎片时间记忆
- **听力练习** — 单词发音听写，训练听力与拼写能力
- **收藏复习** — 标记重点单词，集中复习薄弱词汇
- **学习记录** — 追踪每日学习进度与成果统计
- **个人中心** — 注册/登录、个人信息编辑、偏好设置

## 项目结构

```
entry/src/main/ets/
├── common/              # 公共配置与工具
│   ├── AppConfig.ets    # 应用全局配置（接口地址等）
│   └── FavoriteManager.ts
├── entryability/        # Ability 入口
├── pages/               # 页面
│   ├── Login.ets        # 登录
│   ├── Register.ets     # 注册
│   ├── ForgetPassword.ets
│   ├── Home.ets         # 首页
│   ├── WordLearning.ets # 单词学习
│   ├── WordCarousel.ets # 单词轮播
│   ├── WordLibrary.ets  # 词汇库
│   ├── ListeningPage.ets# 听力练习
│   ├── FavoritesPage.ets# 收藏复习
│   ├── StudyRecords.ets # 学习记录
│   ├── StudyTab.ets     # 学习 Tab
│   ├── MineTab.ets      # 我的 Tab
│   ├── MainPage.ets     # 主页面
│   ├── Settings.ets     # 设置
│   └── EditProfilePage.ets
```

## 环境要求

- **DevEco Studio** 5.0+
- **HarmonyOS SDK** 5.1.1(19)+
- **API Version** 12+
- **Ohpm** 最新版本

## 快速开始

```bash
# 克隆项目
git clone https://git.caelorae.com/xiaomi250/HarmonyOS-vocabulary-learning-software.git

# 使用 DevEco Studio 打开项目根目录
# 等待 ohpm 依赖自动安装完成
# 修改 entry/src/main/ets/common/AppConfig.ets 中的 BASE_URL 为你的后端地址
# 连接设备或启动模拟器，点击运行
```

## 许可

本项目基于 Apache License 2.0 许可协议开源。
