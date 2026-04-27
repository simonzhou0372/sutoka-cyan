# 数据源配置用户指南

本文档详细介绍如何使用 JSON 配置文件来添加新的数据源。不需要编程基础，按照示例修改即可。

## 什么是数据源配置？

数据源配置文件告诉应用程序如何连接到一个网站或 API，包括：
- 网站的地址是什么
- 如何进行搜索
- 如何获取内容详情
- 是否需要登录验证
- 支持哪些功能（下载、收藏、流媒体播放等）

## 基础结构

每个配置文件都必须包含以下核心字段：

```json
{
  "id": "my_source",
  "name": "我的数据源",
  "version": 1,
  "baseUrl": "https://example.com",
  "description": "这个数据源的用途说明"
}
```

**字段说明：**

| 字段 | 必填 | 说明 | 示例 |
|------|------|------|------|
| id | 是 | 唯一标识符，不能与其他数据源重复 | "pixiv" |
| name | 是 | 显示名称 | "Pixiv 图片" |
| version | 是 | 配置版本号，更新配置时递增 | 1 |
| baseUrl | 是 | 网站的根地址 | "https://www.pixiv.net" |
| description | 否 | 配置的简要说明 | "イラストと漫画ソース" |

## 支持的媒体类型

`mediaTypes` 字段指定该数据源支持的媒体类型：

```json
"mediaTypes": ["image", "manga"]
```

可选值：
- `image` - 图片
- `manga` - 漫画/图集
- `video` - 视频
- `audio` - 音频/音声

## 功能开关

以下字段控制数据源支持的功能：

```json
"downloadEnabled": true,
"longPressSaveImageEnabled": true
```

| 字段 | 说明 | 可选值 |
|------|------|--------|
| downloadEnabled | 是否允许下载 | true / false |
| longPressSaveImageEnabled | 是否支持长按保存图片 | true / false |

## 搜索配置 (search)

搜索配置告诉应用程序如何搜索内容：

```json
"search": {
  "responseType": "json",
  "pathTemplate": "/api/search/{{keyword}}?page={{page}}",
  "itemSelectorOrPath": "data.results",
  "idSelectorOrPath": "id",
  "titleSelectorOrPath": "title",
  "subtitleSelectorOrPath": "author",
  "coverSelectorOrPath": "coverUrl"
}
```

**字段说明：**

| 字段 | 说明 | 示例 |
|------|------|------|
| responseType | 返回数据的格式 | "json" 或 "html" |
| pathTemplate | 搜索请求的路径模板 | "/search?q={{keyword}}&p={{page}}" |
| itemSelectorOrPath | 如何定位搜索结果列表 | "div.result" 或 "data.items" |
| idSelectorOrPath | 如何从每个结果中提取ID | "id" 或 "a[href]" |
| titleSelectorOrPath | 如何提取标题 | "title" 或 "h3.name" |
| subtitleSelectorOrPath | 如何提取副标题 | "author" 或 ".subtitle" |
| coverSelectorOrPath | 如何提取封面图 | "img.cover" 或 "cover.url" |

**关于路径模板：**

路径模板使用双大括号 `{{变量名}}` 来表示动态内容：
- `{{keyword}}` - 搜索关键词
- `{{page}}` - 页码
- `{{id}}` - 详情页ID

### 搜索分区 (sections)

一个数据源可以有多个搜索分区，每个分区有自己的默认关键词和排序选项：

```json
"sections": [
  {
    "id": "popular",
    "label": "热门",
    "defaultKeyword": "",
    "sortOptions": [
      { "id": "popular", "label": "排行榜", "pathTemplate": "/popular?page={{page}}" }
    ]
  },
  {
    "id": "new",
    "label": "最新",
    "defaultKeyword": "",
    "sortOptions": [
      { "id": "newest", "label": "最新", "pathTemplate": "/newest?page={{page}}" },
      { "id": "oldest", "label": "最早", "pathTemplate": "/newest?page={{page}}&sort=asc" }
    ]
  }
],
"defaultSectionId": "popular"
```

**分区字段说明：**

| 字段 | 说明 |
|------|------|
| id | 分区唯一标识符 |
| label | 显示标签 |
| defaultKeyword | 默认搜索关键词（可以为空） |
| sortOptions | 排序选项列表 |
| defaultSectionId | 默认分区ID |

### HTML 解析的特殊字段

当 `responseType` 为 "html" 时，需要使用 CSS 选择器：

```json
"search": {
  "responseType": "html",
  "pathTemplate": "/search?q={{keyword}}&page={{page}}",
  "itemSelectorOrPath": "div.item",
  "linkSelector": "a",
  "linkAttribute": "href",
  "coverAttribute": "src",
  "displayMode": "e"
}
```

| 字段 | 说明 |
|------|------|
| linkSelector | 链接使用的 CSS 选择器 |
| linkAttribute | 从链接元素中提取哪个属性 | "href" |
| coverAttribute | 从封面元素中提取哪个属性 | "src" 或 "style" |
| displayMode | 显示模式 | "e" 表示扩展模式 |
| tagAttribute | 标签/分类的属性 | "title" 或 "alt" |

### JSON 路径的特殊字符

JSON 类型的路径使用点号 `.` 分隔层级：

```json
"itemSelectorOrPath": "body.results"
"titleSelectorOrPath": "title"
```

如果属性名包含特殊字符（如连字符 `-`），需要用反斜杠转义：

```json
"tagsSelectorOrPath": "tags.i18n.en\\-us.name"
```

这里提取的是 `tags.i18n.en-us.name` 中的标签名称。

## 详情页配置 (resolve)

当用户点击某个搜索结果时，需要知道如何获取详细内容：

```json
"resolve": {
  "responseType": "json",
  "pathTemplate": "/api/detail/{{id}}",
  "titleSelectorOrPath": "title",
  "descriptionSelectorOrPath": "description",
  "coverSelectorOrPath": "cover",
  "streamItemsSelectorOrPath": "streams",
  "streamUrlSelectorOrPath": "url",
  "streamLabelSelectorOrPath": "name",
  "downloadItemsSelectorOrPath": "downloads",
  "downloadUrlSelectorOrPath": "url",
  "downloadLabelSelectorOrPath": "name"
}
```

**字段说明：**

| 字段 | 说明 |
|------|------|
| titleSelectorOrPath | 如何提取标题 |
| descriptionSelectorOrPath | 如何提取描述 |
| coverSelectorOrPath | 如何提取封面图 |

**流媒体/播放资源：**

| 字段 | 说明 |
|------|------|
| streamItemsSelectorOrPath | 播放资源列表的位置 |
| streamUrlSelectorOrPath | 播放地址的提取路径 |
| streamLabelSelectorOrPath | 显示标签的提取路径 |
| streamTypeSelectorOrPath | 资源类型的提取路径 |

**下载资源：**

| 字段 | 说明 |
|------|------|
| downloadItemsSelectorOrPath | 下载资源列表的位置 |
| downloadUrlSelectorOrPath | 下载地址的提取路径 |
| downloadLabelSelectorOrPath | 显示标签的提取路径 |
| downloadTypeSelectorOrPath | 资源类型的提取路径 |

**画廊/图集（漫画）：**

| 字段 | 说明 |
|------|------|
| galleryItemsSelectorOrPath | 图片列表的位置 |
| galleryUrlSelectorOrPath | 图片地址的提取路径 |
| galleryJumpPageSelectorOrPath | 翻页元素的选择器 |
| galleryJumpPageImageSelectorOrPath | 翻页后图片的选择器 |

### 使用正则表达式提取

有些网站的图片地址不是直接作为属性值，而是嵌入在样式表中：

```json
"coverExtractionRegex": "url\\(([^)]+)\\)"
"galleryUrlExtractionRegex": "url\\(([^)]+)\\)"
```

正则表达式 `url\(([^)]+)\)` 会从 `url(http://example.com/image.jpg)` 中提取 `http://example.com/image.jpg`。

## 认证配置 (auth)

如果数据源需要登录，需要配置认证方式：

### Cookie 认证

```json
"auth": {
  "mode": "cookie",
  "required": false,
  "cookieFields": ["PHPSESSID", "member_id"]
}
```

| 字段 | 说明 |
|------|------|
| mode | 认证模式："cookie"、"form" 或 "oauth" |
| required | 是否必须登录 |
| cookieFields | 需要保存的 Cookie 字段名列表 |

### OAuth 认证（OAuth2）

```json
"auth": {
  "mode": "oauth",
  "required": true,
  "oauth": {
    "enabled": true,
    "authorizationUrl": "https://oauth.example.com/login?...",
    "tokenUrl": "https://oauth.example.com/token",
    "clientId": "your_client_id",
    "clientSecret": "your_client_secret",
    "redirectUri": "app://callback",
    "scopes": ["read"],
    "tokenPathInCallback": "code"
  }
}
```

| 字段 | 说明 |
|------|------|
| authorizationUrl | 授权页面地址 |
| tokenUrl | 获取令牌的地址 |
| clientId | 客户端ID |
| clientSecret | 客户端密钥 |
| redirectUri | 回调地址 |
| scopes | 权限范围 |
| tokenPathInCallback | 授权码在回调中的参数名 |

### 表单认证

```json
"auth": {
  "mode": "form",
  "required": true
}
```

表单认证需要用户在应用中输入用户名和密码。

## 自定义请求头 (headers)

可以为请求添加额外的 HTTP 头：

```json
"headers": {
  "User-Agent": "Mozilla/5.0 (Windows NT 10.0; ...) Chrome/124.0 Safari/537.36",
  "Referer": "https://www.example.com/"
}
```

常见用途：
- 伪装浏览器访问
- 通过来源验证

## 收藏配置 (favorites)

配置收藏功能的 API：

```json
"favorites": {
  "responseType": "html",
  "pathTemplate": "/favorites?page={{page}}",
  "itemSelectorOrPath": "div.fav-item",
  "idSelectorOrPath": "a",
  "titleSelectorOrPath": "title",
  "categories": [
    { "id": "all", "label": "所有收藏" },
    { "id": "1", "label": "收藏夹 1" },
    { "id": "2", "label": "收藏夹 2" }
  ],
  "categoryParamKey": "favcat",
  "defaultCategoryId": "all"
}
```

| 字段 | 说明 |
|------|------|
| categories | 收藏分类列表 |
| categoryParamKey | 分类参数的名称 |
| defaultCategoryId | 默认分类ID |

## 使用示例

### 示例 1：JSON API 数据源

这是一个最小化的 JSON API 配置示例：

```json
{
  "id": "my_api",
  "name": "我的 API",
  "version": 1,
  "baseUrl": "https://api.example.com",
  "mediaTypes": ["image"],
  "downloadEnabled": true,
  "search": {
    "responseType": "json",
    "pathTemplate": "/search?q={{keyword}}&page={{page}}",
    "itemSelectorOrPath": "results",
    "idSelectorOrPath": "id",
    "titleSelectorOrPath": "title",
    "subtitleSelectorOrPath": "author",
    "coverSelectorOrPath": "thumbnail"
  },
  "resolve": {
    "responseType": "json",
    "pathTemplate": "/detail/{{id}}",
    "titleSelectorOrPath": "title",
    "descriptionSelectorOrPath": "description",
    "coverSelectorOrPath": "cover",
    "downloadItemsSelectorOrPath": "images",
    "downloadUrlSelectorOrPath": "url",
    "downloadLabelSelectorOrPath": "name"
  }
}
```

### 示例 2：HTML 网页数据源

这是一个 HTML 网页的配置示例：

```json
{
  "id": "my_gallery",
  "name": "我的画廊",
  "version": 1,
  "baseUrl": "https://gallery.example.com",
  "mediaTypes": ["image", "manga"],
  "downloadEnabled": true,
  "longPressSaveImageEnabled": true,
  "search": {
    "responseType": "html",
    "pathTemplate": "/search?q={{keyword}}&page={{page}}",
    "itemSelectorOrPath": ".gallery-item",
    "idSelectorOrPath": "a",
    "titleSelectorOrPath": "img",
    "coverSelectorOrPath": "img",
    "coverAttribute": "src",
    "linkSelector": "a",
    "linkAttribute": "href"
  },
  "resolve": {
    "responseType": "html",
    "pathTemplate": "/view/{{id}}",
    "titleSelectorOrPath": "h1.title",
    "descriptionSelectorOrPath": ".description",
    "coverSelectorOrPath": ".cover",
    "coverAttribute": "style",
    "coverExtractionRegex": "url\\(([^)]+)\\)",
    "galleryItemsSelectorOrPath": ".pages a",
    "galleryUrlSelectorOrPath": "img",
    "galleryUrlAttribute": "src"
  }
}
```

### 示例 3：需要 Cookie 认证的数据源

```json
{
  "id": "private_gallery",
  "name": "私人画廊",
  "version": 1,
  "baseUrl": "https://private.example.com",
  "mediaTypes": ["image"],
  "auth": {
    "mode": "cookie",
    "required": true,
    "cookieFields": ["session_id", "user_token"]
  },
  "downloadEnabled": true,
  "search": {
    "responseType": "json",
    "pathTemplate": "/api/list?q={{keyword}}&p={{page}}",
    "itemSelectorOrPath": "data",
    "idSelectorOrPath": "id",
    "titleSelectorOrPath": "name",
    "coverSelectorOrPath": "thumb"
  },
  "resolve": {
    "responseType": "json",
    "pathTemplate": "/api/item/{{id}}",
    "titleSelectorOrPath": "name",
    "downloadItemsSelectorOrPath": "files",
    "downloadUrlSelectorOrPath": "url",
    "downloadLabelSelectorOrPath": "filename"
  }
}
```

## 如何使用配置

1. **创建配置文件**
   在应用的配置目录中创建一个新的 `.json` 文件，例如 `my_source.json`。

2. **复制配置内容**
   使用上面的示例作为模板，修改为您所需的配置。

3. **导入配置**
   将配置内容复制到应用中，或使用应用的"添加数据源"功能粘贴 JSON。

4. **测试配置**
   尝试搜索内容，检查详情页是否能正确加载，验证功能是否正常。

## 调试技巧

如果配置不工作，可以检查：

1. **路径是否正确**
   - `pathTemplate` 中的路径是否与实际 API 匹配
   - 变量名是否正确（`{{keyword}}`、`{{page}}`、`{{id}}`）

2. **选择器是否正确**
   - 对于 HTML：使用浏览器的开发者工具检查元素
   - 对于 JSON：检查 API 返回的数据结构

3. **检查错误信息**
   - 应用通常会显示错误提示，根据提示调整配置

## 常见问题

**Q: 配置文件应该放在哪里？**
A: 放在应用的配置目录中，通常是应用数据文件夹下的 `configs` 目录。

**Q: 如何找到正确的 CSS 选择器？**
A: 在电脑浏览器中打开目标网页，右键点击元素，选择"检查"，查看元素的 class 或 id。

**Q: 配置文件支持中文吗？**
A: 支持，但建议使用 UTF-8 编码保存文件。

**Q: 如何更新配置？**
A: 修改 `version` 字段的值（递增数字），应用会识别为新配置。

**Q: 需要登录怎么办？**
A: 设置 `auth.required` 为 `true`，并选择合适的认证模式。

---

如果需要更多帮助，请查阅项目文档或提交问题反馈。