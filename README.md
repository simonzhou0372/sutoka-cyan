# Sutoka Cyan

<p align="center">
  <img src="./icon.png" width="128" alt="Sutoka Cyan Logo"/>
</p>

<p align="center">
  <strong>🎵 📺 📚 🎨 — 多媒体聚合发现客户端</strong>
</p>

<p align="center">
  在一个应用中探索和享受来自多个站点的视频、音频、漫画和插画。
</p>

---

## ✨ 功能特点

### 🎯 多站点聚合
- 支持 **Hanime1**、**ASMR.one**、**Pixiv**、**E-Hentai** 等多个站点
- 每个站点独立 Tab，支持板块筛选（热门、最新、推荐）
- 智能标签搜索与自动补全

### 🎨 动画风格界面
- **毛玻璃**面板效果，柔和模糊
- 默认深色模式，色彩鲜明
- 流畅的动画和过渡效果

### 📥 下载与收藏
- 离线下载媒体文件
- 本地收藏与云端同步
- 有序的媒体库管理

### 🔒 隐私保护与绕过
- **Cloudflare 绕过**（Android/iOS）
- Cookie 身份验证
- Pixiv OAuth 支持

### 🛠️ 高度可扩展
- 通过 **JSON 配置文件**添加新站点，无需修改代码
- 通用爬虫支持 HTML 解析和 JSON API

---

## 📱 支持的站点

| 站点 | 媒体类型 | 认证方式 |
|------|----------|----------|
| 🎬 Hanime1 | 视频 | — |
| 🎧 ASMR.one | 音频 | — |
| 🖼️ Pixiv | 插画、漫画 | OAuth |
| 📚 E-Hentai | 图片、漫画 | Cookie |

---

## 🚀 快速开始

```bash
# 安装依赖
flutter pub get

# 在 Windows 运行
flutter run -d windows

# 在 Android 运行
flutter run -d android

# 构建发布版本
flutter build apk --release
flutter build windows --release
```

---

## 🏗️ 项目结构

```
lib/
├── app/                    # 应用入口、路由、主题
├── core/                   # 路由、工具函数
├── features/              # 功能模块
│   ├── discover/          # 搜索与发现
│   ├── home/              # 首页推荐
│   ├── library/           # 收藏与收藏夹
│   ├── downloads/         # 下载管理
│   ├── media/              # 媒体播放与阅读
│   ├── settings/          # 应用设置
│   └── source/            # 源站运行时与配置
└── shared/                # 共享模型、提供器、组件

assets/
└── configs/               # JSON 源站配置文件
```

---

## 📖 使用指南

### 搜索媒体
1. 点击右上角的**搜索图标**
2. 选择目标**站点**
3. 输入关键词或选择**标签**
4. 点击搜索查看结果

### 标签筛选
1. 在搜索页面，点击**"添加 tag"**
2. 从热门标签中选择或手动输入
3. 组合多个标签获得精确结果

### 下载媒体
1. 打开任意媒体条目
2. 点击**下载按钮**
3. 选择**流媒体**（视频/音频）或**图库**（图片）
4. 文件将保存到您设置的下载路径

### 管理收藏
- **本地收藏**：无需账号，随时保存
- **云端收藏**：同步到您的站点账户（部分站点支持）

---

## 🔧 添加自定义站点

在 `assets/configs/` 目录下创建 JSON 文件，示例结构：

```json
{
  "id": "my_source",
  "name": "我的站点",
  "version": 1,
  "baseUrl": "https://api.example.com",
  "mediaTypes": ["video"],
  "search": {
    "responseType": "json",
    "pathTemplate": "/search?q={{keyword}}&page={{page}}",
    "itemSelectorOrPath": "results",
    "titleSelectorOrPath": "title",
    "coverSelectorOrPath": "thumbnail"
  }
}
```

> 💡 查看 `assets/configs/` 下已有的配置文件，了解选择器、认证和 Cloudflare 设置的实际用法。

---

## ⚙️ 系统要求

- **Flutter** 3.24+
- **Dart** 3.0+
- Android 5.0+ / iOS 12+ / Windows 10+

---

## 📄 开源协议

MIT License — 可自由使用、修改和分发。

---

<p align="center">
  用 ❤️ 为多媒体爱好者打造
</p>