# 电脑端（Windows exe）方案

> 结论：**不另起技术栈，用同一套 Flutter 代码库出 Windows 桌面版**。业务层（解析、下载、历史、设置）100% 复用，只替换「保存位置、剪贴板、分享入口、窗口外壳」四处平台差异，打包走 `flutter build windows` + Inno Setup。

---

## 1. 为什么是 Flutter Windows，而不是 Electron / Tauri

| 维度 | Flutter Windows（推荐） | Electron 套壳 | Tauri |
| --- | --- | --- | --- |
| 代码复用 | 解析器、状态、UI 全复用，一套 bug 修两遍变成修一遍 | 需用 Node 重写全部业务逻辑 | 需用 Rust + 前端重写 |
| 安装包体积 | 约 20–35 MB（含 Flutter 引擎） | 80–150 MB | 约 8–15 MB |
| 内存占用 | 中（Skia 渲染） | 高（Chromium 多进程） | 低（系统 WebView2） |
| 网络能力 | `dio` 原生请求，无 CORS，无需主进程代理 | 需主进程转发绕 CORS | 需 Rust 侧发请求 |
| 剪贴板位图 | `super_clipboard` 直接写 CF_DIB/PNG | 需 native 模块 | 需 Rust 插件 |
| 与手机端一致性 | 像素级一致（同一 Widget 树） | 需另写一套 UI | 需另写一套 UI |
| 风险 | Windows 构建需在 Windows 机器上跑 | 依赖体积与更新包管理 | WebView2 运行时依赖系统版本 |

三条硬性理由：

1. **解析器是纯 Dart**，复用后行为完全一致，不会出现「手机能取、电脑取不到」的分裂；
2. 桌面端不需要浏览器同源策略，`dio` 直连 `mp.weixin.qq.com` 即可，比 Electron 少一层主进程 IPC；
3. 你已有 Flutter 工程经验，维护成本最低。

---

## 2. 复用边界

### 直接复用（零改动）

```
core/utils/url_utils.dart           链接提取 / 归一化 / 原图改写 / 文件名
features/article/data/*             抓取 + DOM 解析 + 缓存仓库
features/article/domain/*           ParsedArticle / ArticleImage
core/providers/app_providers.dart   Dio、仓库、DAO 装配
features/history/*                  历史 DAO 与保留策略（切 ffi 工厂）
features/settings/*                 偏好读写（shared_preferences 支持 Windows）
shared/widgets/*                    全部 UI 组件
```

### 平台分流（已内置）

| 能力 | 手机 | Windows |
| --- | --- | --- |
| 图片保存 | `gal` 写入相册 | `file_saver` 写入「下载」目录，返回绝对路径 |
| 复制图片 | 系统剪贴板位图 | `super_clipboard` → CF_DIB / PNG |
| 数据库 | 系统 sqlite | `sqflite_common_ffi` + `sqlite3_flutter_libs`（自动带 dll） |
| 分享入口 | Android intent-filter | 无系统分享面板，改为**拖拽 / Ctrl+V / 命令行参数** |
| 窗口 | 全屏 + 底部导航 | 可缩放窗口 + 左侧导航栏（≥1000dp 自动切换） |

`main.dart` 里已有平台判断：

```dart
if (Platform.isWindows || Platform.isLinux) {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;
}
```

### 需要为桌面补的三件事（建议按此顺序做）

1. **窗口记忆**：`window_manager` 包，记住尺寸/位置/最大化状态，最小 960×640。
2. **键盘与拖拽**：`Ctrl/Cmd+V` 直接解析剪贴板；把链接从浏览器拖进窗口即解析（`desktop_drop`）。
3. **批量另存为目录**：现在批量保存逐张落盘到下载目录；桌面端更合适「选一个文件夹，一次性写入并保留原始顺序」，用 `file_selector` 拿目录再做文件写入。

代码位置建议：新增 `lib/shared/layout/desktop_window.dart`（窗口初始化）与 `lib/shared/services/desktop_drop_service.dart`（拖拽），在 `main.dart` 中仅对桌面端调用，手机端零影响。

---

## 3. 桌面布局

现有实现已经按断点响应，无需重写页面：

| 宽度 | 布局 |
| --- | --- |
| < 650 dp | 手机单列，底部导航 |
| 650–1000 dp | 平板单列，内容限宽 860–900 dp 居中 |
| ≥ 1000 dp | 左侧 236 dp 导航栏（含品牌区），内容区限宽 1080 dp |

首页在宽屏下自动变成「左：操作区 + 使用说明，右：最近解析」的双栏；结果页图文区域限宽 860 dp，避免 4K 屏上图片被拉成巨幅。图片网格列数随宽度 3→4→5。

后续可升级为三栏（历史列表 | 结果 | 图片详情），把 `StatefulShellRoute` 的 history 分支与结果页做成并排，属于增量改动，不影响手机端。

---

## 4. 打包链路

### 4.1 构建

在 Windows 机器上（需 Visual Studio 2022 + Desktop development with C++）：

```powershell
flutter pub get
flutter build windows --release
# 产物：build\windows\x64\runner\Release\
#   wx_article_kit.exe
#   flutter_windows.dll
#   data\ (icudtl.dat, app.so, flutter_assets)
#   若干插件 dll（super_native_extensions.dll、sqlite3.dll 等）
```

发布时**必须整目录分发**，exe 不能单独拷走。

### 4.2 安装包（Inno Setup 6）

脚本已放在 `packaging/windows/inno_setup.iss`，改两个变量即可：

```ini
#define MyAppVersion "1.0.0"
#define MyAppPublisher "寇豆码"
```

编译：

```powershell
& "C:\Program Files (x86)\Inno Setup 6\ISCC.exe" packaging\windows\inno_setup.iss
# 输出：packaging\windows\output\公众号取图_Setup_1.0.0.exe
```

脚本包含：中文安装向导、可选桌面图标、开始菜单项、卸载时清理安装目录（保留用户数据目录）、`WizardStyle=modern`、LZMA2 极限压缩（约 12–18 MB）。

### 4.3 图标

`windows/runner/resources/app_icon.ico` 已替换为品牌图标（16–256 多尺寸），与手机端同一视觉；源图在 `assets/branding/app_icon_1024.png`，可用于商店/关于页。

### 4.4 代码签名（可选但强烈建议）

未签名 exe 会触发 SmartScreen「未知发布者」。拿到代码签名证书后：

```powershell
signtool sign /fd SHA256 /tr http://timestamp.digicert.com /td SHA256 ^
  /f cert.pfx /p <password> "build\windows\x64\runner\Release\wx_article_kit.exe"
```

对安装包再签一次；顺序必须是「先签 exe，再打包，再签安装包」。

### 4.5 更新策略（三档，按需选）

1. **手动**：关于页放「检查更新」按钮，打开 GitHub Releases / 你的下载页（改动最小）；
2. **半自动**：启动时请求一个 `version.json`，发现新版本弹提示并下载安装包（无需额外依赖）；
3. **自动**：`winsparkle` / 自建增量更新，成本最高，等用户量起来再做。

---

## 5. 桌面端验收清单

- [ ] 最小窗口 960×640 下无横向滚动条、无文字截断
- [ ] 125% / 150% 缩放下布局正常（已限制文字缩放 0.9–1.25）
- [ ] 深色模式下标题栏与内容区不出现白边
- [ ] 复制图片后可粘贴进微信 / Word / PPT
- [ ] 批量保存 20 张，进度条不卡 UI（并发 3，`setState` 合并）
- [ ] 关闭再打开，历史记录、主题、清理策略都还在
- [ ] 无网络时给出「网络请求失败」而不是转圈
- [ ] 安装包在干净虚拟机（无 VS 运行库）能启动

---

## 6. 路线图

| 阶段 | 内容 |
| --- | --- |
| P1（当前） | 单窗口 + 自适应布局 + 全部核心功能 + Inno Setup 打包 |
| P2 | 窗口记忆、Ctrl+V / 拖拽解析、批量另存为目录、右键菜单（复制/另存/打开链接） |
| P3 | 三栏工作台、多选图片、按公众号归档到子目录、导出 Markdown |
| P4 | 自动更新、代码签名、便携版（zip 免安装） |

---

## 附：iOS 分享扩展（手机端遗留项）

`receive_sharing_intent` 的 iOS 侧需要一个 Share Extension：

1. Xcode 打开 `ios/Runner.xcworkspace`，File → New → Target → **Share Extension**，命名 `ShareExtension`；
2. 主 App 与 Extension 都开启 **App Groups**（如 `group.com.koudouma.wxArticleKit`）；
3. 把插件文档里的 `ShareViewController.swift` 与 `Info.plist` 配置贴进新 target；
4. Extension 的 `NSExtensionActivationRule` 设为 `TRUEPREDICATE`（或只接受 `public.plain-text`）；
5. 主 App `Info.plist` 加 `AppGroupId` 键，值与 App Group 一致。

未配置时 iOS 仍可通过「复制链接 → 打开 App 顶部提示解析」使用，功能不缺失，只是少一步直达。
