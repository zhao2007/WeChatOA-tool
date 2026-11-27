# 公众号取图（wx_article_kit）

粘贴一条微信公众号文章链接，把**封面**和**正文图片**一次取全：可以复制图片、下载原图、查看图片直链，也能一键复制或导出原文 HTML。全部解析在本机完成，不经过任何第三方服务器。

> Flutter 3.27 / Dart 3.6 · Material 3 · Riverpod 2 · GoRouter · SQLite

---

## 界面

| 解析 · 浅色 | 解析 · 深色 |
| --- | --- |
| ![解析页](docs/screenshots/01-home-light.png) | ![深色解析页](docs/screenshots/02-home-dark.png) |

![解析结果](docs/screenshots/03-result.png)

| 设置 | 历史记录 |
| --- | --- |
| ![设置](docs/screenshots/04-settings.png) | ![历史](docs/screenshots/05-history.png) |

> 截图来自桌面端构建（与手机端同一套 Widget），尺寸为桌面窗口；手机端自动切换为底部导航与单列布局。

---

## 功能对照

| 需求 | 实现位置 | 说明 |
| --- | --- | --- |
| 一键解析公众号链接 | 首页 `parse_page.dart` | 粘贴 / 读剪贴板 / 从微信分享直达，自动识别分享文案里的链接 |
| 提取图片，封面单独列出 | 结果页 `article_result_page.dart` | 封面 16:9 大图卡片，正文图九宫格，封面不计入正文序列 |
| 复制图片 | `MediaService.copyImage` | 走系统剪贴板写位图（Android/iOS/Windows），失败自动退回复制链接 |
| 下载图片 | `MediaService.saveImage` | 手机存入相册「公众号取图」；桌面存到下载目录；默认取 `/0` 原图 |
| 查看图片链接 | 图片长按菜单 / 看图页底栏 | 显示完整直链，可复制或用浏览器打开 |
| 一键复制 / 下载 HTML | 结果页导出区、`html_preview_page.dart` | 正文片段或完整页面，可复制到剪贴板、保存为 `.html` 单文件 |
| 历史记录 | `features/history` | SQLite 存储，按「今天 / 昨天 / 本周 / 本月」分组，同一链接自动去重更新 |
| 自动删除历史（也可不删） | 设置页 | 开关 + 保留天数（1/3/7/30/90）+ 条数上限（50/100/300/1000），双上限 |
| 黑夜主题 | 设置页 / 首页右上角 | 跟随系统 / 浅色 / 深色，持久化，状态栏同步 |
| 微信分享直达（安卓） | `AndroidManifest.xml` + `ShareIntentService` | 微信「…」→ 分享 → 公众号取图，冷启动与热启动都能接住 |
| 电脑端 exe | 同一代码库自适应布局 | 见 [`docs/desktop-windows.md`](docs/desktop-windows.md) |

---

## 快速开始

```bash
flutter pub get

# 手机
flutter run -d <device-id>

# 安卓安装包（需本机装好 Android SDK）
flutter build apk --release --split-per-abi

# Windows（需在 Windows 机器上执行）
flutter build windows --release
```

Windows 安装包：用 Inno Setup 编译 `packaging/windows/inno_setup.iss`，产物在 `packaging/windows/output/`。

### 环境要求

- Flutter ≥ 3.27（Dart 3.6）
- Android `minSdk 23`（`super_clipboard` 要求），`compileSdk` 跟随 Flutter 默认
- iOS 12+；保存相册需 `NSPhotoLibraryAddUsageDescription`（已在 `Info.plist` 配好）

---

## 目录结构

```
lib/
├── main.dart                     # 平台初始化（桌面 ffi sqlite）+ ProviderScope
├── app.dart                      # MaterialApp.router、主题、分享入口监听
├── core/
│   ├── constants/                # UA、Referer、断点、并发数
│   ├── error/app_failure.dart    # 类型化异常（删除/验证页/网络…）
│   ├── providers/                # Dio、仓库、DAO、设置仓库等基础依赖
│   ├── theme/app_theme.dart      # M3 亮/暗主题、字号、圆角、按钮规范
│   └── utils/url_utils.dart      # 链接提取/归一化、原图地址、文件名
├── features/
│   ├── article/
│   │   ├── data/                 # 抓取 + DOM 解析 + 缓存仓库
│   │   ├── domain/               # ParsedArticle / ArticleImage
│   │   └── presentation/         # 首页、结果页、看图页、HTML 页、Provider
│   ├── history/                  # SQLite DAO、保留策略、历史页
│   └── settings/                 # 偏好模型、持久化、设置页
├── routes/app_router.dart        # StatefulShellRoute：解析/历史/设置 + 三个详情页
└── shared/
    ├── services/                 # 媒体保存、剪贴板、分享入口
    └── widgets/                  # 卡片、区块标题、空状态、骨架屏、提示
test/                             # 34 个单测：解析器 / URL 工具 / 保留策略
```

---

## 关键实现说明

### 1. 抓取：UA 与 Referer

微信文章对 UA 敏感，非微信 UA 可能拿到精简页（正文图缺失）。请求固定使用 iPhone 微信 UA 与 `Referer: https://mp.weixin.qq.com/`，并按字节读取后自行 UTF-8 解码，避免个别页面缺 charset 导致乱码。

### 2. 解析锚点（已用真实文章验证）

| 字段 | 取值方式 |
| --- | --- |
| 标题 | `#activity-name` → `og:title` → `var msg_title` |
| 公众号 | `#js_name` |
| 作者 | `#js_author_name` → `meta[name=author]`（与公众号同名时忽略） |
| 发布时间 | `#publish_time` → `var ct`（秒级时间戳） |
| 封面 | `var msg_cdn_url` → `og:image` → `#js_cover` |
| 正文图 | `#js_content img` 的 `data-src`（`src` 通常是占位图），附带 `background-image` 里的图 |
| 正文快照 | `#js_content` 的 innerHTML，把 `data-src` 提升为 `src` |

过滤规则：只保留 `qpic.cn` / `qlogo.cn` 等图床域名，丢弃表情与图标（`res.wx.qq.com`），按原图地址去重，封面从正文图里剔除。

### 3. 原图：把 `/640` 换成 `/0`

微信 CDN 的路径末段是宽度变体：`.../640?wx_fmt=jpeg` 是压缩图，`.../0?wx_fmt=jpeg` 是原图（实测 1080×607 → 1280×719）。下载与复制默认取原图，设置里可关。

### 4. 复制图片为什么要兜底

`Clipboard.setData` 只能放文本。位图走 `super_clipboard` 写入系统剪贴板：Android 需要平台剪贴板与 ContentProvider 配合，部分接收方（如某些 IM）不识别图片剪贴板项；iOS 需要前台且用户授权。任一环节失败都会自动退化为「复制图片链接」，并用不同的 Toast 文案区分，避免用户以为复制成功。

### 5. 历史记录与自动清理

- 主键之外给 `canonical_url` 加唯一索引，重复解析同一篇只更新不新增；
- 归一化会去掉 `scene` / `click_id` / `#wechat_redirect`，保留 `__biz + mid + idx + sn`；
- 清理是「时间 + 条数」双上限，在应用启动、每次解析入库、修改设置后各触发一次；
- 关闭自动清理即永久保留，只能手动清空。

### 6. 页面状态保持

三个主 Tab 用 `StatefulShellRoute.indexedStack`，切换不丢输入框内容和滚动位置；详情页（结果 / 看图 / HTML）挂在根导航器上，保证全屏且返回栈独立。

---

## 测试

```bash
flutter analyze   # 0 issue
flutter test      # 34 passed
```

覆盖：链接提取（含分享文案、长链接）、链接归一化、原图改写、扩展名推断、文件名清洗、解析器正常/兜底/错误页、封面去重、`data-src` 提升、保留策略边界。

---

## 已知限制

1. **文章被删除 / 违规下架**：微信只返回提示页，解析器会识别并给出「已被删除」文案，无法取图。
2. **验证页**：触发风控时会返回「环境异常」，属于微信侧限制，重试或换网络可解，不保证 100% 成功。
3. **特殊排版**：少数文章把长图切片成 SVG 或 canvas 渲染，只能拿到 `<img>` 与背景图，无法还原 canvas 内容。
4. **iOS 分享入口**：`receive_sharing_intent` 在 iOS 需要额外添加 Share Extension target（见 `docs/desktop-windows.md` 末尾），当前只保证安卓分享面板可用；iOS 仍可用「复制链接 → 打开 App 自动提示」。
5. **完整页面 HTML**：会话内保留；写入历史只保存正文片段（完整页动辄 3–4 MB，不适合入库）。需要完整页时点「重新解析」。
6. **复制超大 HTML**：Android 剪贴板有事务大小上限，超过约 1 MB 可能失败，此时请用「保存为 .html 文件」。

---

## 免责声明

图片与文字版权归原作者所有。本工具仅用于个人备份、排版研究与学习，请勿用于批量搬运或商业再发布。
