# Chromium 轻量客户端裁剪文档（基于 M160.0.8191.0）

- **工作分支**：`lite-client`（基于 `trim` / `fork/main` @ `1c61649f2f` 切出）
- **基线版本**：Chromium `160.0.8191.0`
- **目标平台**：macOS Universal（`arm64` + `x64`）
- **产品形态**：保留完整浏览器基础体验（标签页、地址栏、下载、历史、书签、设置、原生打印、WebRTC），裁掉 Google 服务及重型附加功能。

---

## 1. 能力裁剪矩阵

| 类别 | 功能 | 策略 | 实现方式 |
|---|---|---|---|
| **保留** | 标签页 / 地址栏 / 下载 / 历史 / 书签 / 设置 | 保留 | 默认核心能力及核心 WebUI |
| **保留** | 打印（Printing） | 保留（原生系统打印） | `enable_printing = true`、`enable_basic_print_dialog = true`（因关闭 PDFium，自动关闭 Print Preview，使用 macOS 原生打印对话框） |
| **保留** | WebRTC 音视频通话 | 保留 | 保留 WebRTC 及其开源编解码（VP8/VP9/AV1/Opus）和 `chrome://webrtc-logs`、`chrome://webrtc-internals` |
| **裁剪** | PDF 内置查看与打印预览 | 编译期裁剪 | `enable_pdf = false`、`enable_pdf_save_to_drive = false` |
| **裁剪** | 专有音视频编解码（H.264/AAC/HEVC/Dolby Vision/HLS） | 编译期裁剪 | `proprietary_codecs = false`、`ffmpeg_branding = "Chromium"` 及相关平台解码开关 |
| **裁剪** | Widevine DRM / Library CDM | 编译期裁剪 | `enable_widevine = false`、`enable_library_cdms = false` 等 |
| **裁剪** | 扩展（Extensions） | 运行时禁用 + UI/WebUI 隐藏 | `ChromeExtensionSystem` 强制 `extensions_enabled = false` & `autoupdate_enabled = false`；隐藏应用菜单、macOS 菜单栏、命令与 `chrome://extensions`（注：桌面版 `enable_extensions = false` 在编译期与 `//chrome/browser` 深度耦合，先走运行时彻底禁用） |
| **裁剪** | 开发者工具（DevTools） | 运行时禁用 + UI/WebUI 隐藏 | `DevToolsWindow::AllowDevToolsFor()` 返回 `false`；禁用快捷键与菜单入口；移除 `chrome://inspect` |
| **裁剪** | 密码管理 & 自动填充 | 默认禁用 + UI/WebUI 隐藏 | `PasswordManager` 与 `autofill::prefs` 注册默认值改为 `false`；隐藏菜单命令及 `chrome://password-manager`、`chrome://autofill-*` |
| **裁剪** | Google 账号登录 & 同步（Sync） | 默认/标志位禁用 + UI/WebUI 隐藏 | `kSigninAllowed` 默认 `false`；`syncer::IsSyncAllowedByFlag()` 返回 `false`；移除登录/同步菜单及 WebUI |
| **裁剪** | Safe Browsing / Compose / Screen AI / 端侧翻译 / 语音服务 / 后台模式 / Cast 投屏 / VR / Enterprise Connectors | 编译期 + 运行时裁剪 | GN 开关关闭 + `MediaRouterEnabled()` / `GlicGlobalEnabling` / `kLensOverlay` / `kOfferTranslateEnabled` 源码禁用 |
| **裁剪** | 遥测上报（UMA/UKM）、Variations（Finch）实验拉取、冗余后台组件更新 | 源码禁用 | `ChromeEnabledStateProvider` 禁报、`VariationsService::FetchVariationsSeed()` 短路、`RegisterComponentsForUpdate()` 仅保留证书/TLS 安全组件（CRLSet、PKIMetadata、SSLErrorAssistant） |
| **裁剪** | 多语言资源包 & 伪语言 & 性别变体 | 构建期资源裁剪 | `platform_pak_locales` 仅保留 `en-US`、`zh-CN`；关闭 `translate_genders` 与 `enable_pseudolocales` |

---

## 2. 架构设计：统一 `is_lite_client` 裁剪开关

所有源码级裁剪均通过独立的构建宏 `BUILDFLAG(IS_LITE_CLIENT)` 隔离，既能一键开启/关闭轻量模式，又避免破坏默认 Chromium 配置：

1. **`build/config/lite_client.gni`**：声明 GN 参数 `is_lite_client`（默认 `false`）与 `lite_client_locales`（默认 `["en-US", "zh-CN"]`）。
2. **`build/BUILD.gn`**：定义 `buildflag_header("lite_client_buildflags")`，生成 `#include "build/lite_client_buildflags.h"`。
3. **`tools/lite_client/args_common.gn`**：集中管理 L0（发布优化）+ L1（官方 GN 开关）+ `is_lite_client = true` 参数，由 `args_mac_arm64.gn` 与 `args_mac_x64.gn` 导入复用。

---

## 3. 完整修改清单

### 3.1 构建系统与打包脚本（新增 / 修改）

| 文件 | 变更类型 | 说明 |
|---|---|---|
| `build/config/lite_client.gni` | 新增 | 声明 `is_lite_client` 和 `lite_client_locales` 两个 GN 参数 |
| `build/BUILD.gn` | 修改 | 导入 `lite_client.gni`，新增 `buildflag_header("lite_client_buildflags")` |
| `build/config/locales.gni` | 修改 | 当 `is_lite_client = true` 时将 `platform_pak_locales`、`locales_without_pseudolocales`、`locales_with_pseudolocales` 收敛为 `lite_client_locales`，大幅减少 macOS `.lproj` 与 `.pak` 语言资源 |
| `tools/lite_client/args_common.gn` | 新增 | 轻量客户端共享 GN 参数（含 M160 断言校验说明） |
| `tools/lite_client/args_mac_arm64.gn` | 新增 | macOS Apple Silicon (`arm64`) 构建配置 |
| `tools/lite_client/args_mac_x64.gn` | 新增 | macOS Intel (`x64`) 构建配置 |
| `tools/lite_client/build_mac_universal.sh` | 新增 | 一键构建脚本，支持 `--gn-only`、`--arm64-only` 以及默认 `arm64 + x64` 双架构编译并调用 `chrome/installer/mac/universalizer.py` 合成 Universal `.app` |

### 3.2 核心功能源码裁剪（均受 `BUILDFLAG(IS_LITE_CLIENT)` 控制）

| 模块 | 修改文件 | 修改内容 |
|---|---|---|
| **DevTools** | `chrome/browser/devtools/devtools_window.cc`、`chrome/browser/devtools/BUILD.gn` | `DevToolsWindow::AllowDevToolsFor()` 两个重载直接返回 `false`，彻底禁止打开 DevTools 窗口与检查页面 |
| **Extensions** | `chrome/browser/extensions/chrome_extension_system.cc`、`chrome/browser/extensions/BUILD.gn` | `ChromeExtensionSystem::Shared::Init()` 强制 `extensions_enabled = false` 且关闭 `autoupdate_enabled` |
| **Password Manager** | `components/password_manager/core/browser/password_manager.cc`、`components/password_manager/core/browser/BUILD.gn` | `kCredentialsEnableService`、`kCredentialsEnableAutosignin`、`kCredentialsEnablePasskeys`、`kAutomatedPasswordChangeEnabled` 默认值改为 `false` |
| **Autofill** | `components/autofill/core/common/autofill_prefs.cc`、`components/autofill/core/common/BUILD.gn` | 地址、信用卡、CVC、优惠券、邮箱验证及所有 `AutofillAi*` 偏好默认改为 `false` |
| **Google Sign-in** | `components/signin/internal/identity_manager/primary_account_manager.cc`、`components/signin/internal/identity_manager/BUILD.gn` | `prefs::kSigninAllowed` 默认值改为 `false` |
| **Sync** | `components/sync/base/command_line_switches.cc`、`components/sync/base/BUILD.gn` | `syncer::IsSyncAllowedByFlag()` 直接返回 `false`（等效全局 `--disable-sync`） |
| **Translate** | `chrome/browser/ui/browser_ui_prefs.cc`、`chrome/browser/ui/BUILD.gn` | `translate::prefs::kOfferTranslateEnabled` 默认值改为 `false` |
| **Glic (Gemini)** | `chrome/browser/glic/public/glic_enabling.cc`、`chrome/browser/glic/BUILD.gn` | `GlicGlobalEnabling::IsEnabledByGlobalCriteria()` 直接返回 `false` |
| **Google Lens** | `components/lens/lens_features.cc`、`components/lens/BUILD.gn` | `lens::features::kLensOverlay` 默认改为 `FEATURE_DISABLED_BY_DEFAULT` |
| **Media Router / Cast** | `chrome/browser/media/router/media_router_feature.cc`、`chrome/browser/media/router/BUILD.gn` | `MediaRouterEnabled()` 直接返回 `false` |
| **Metrics 遥测** | `chrome/browser/metrics/chrome_metrics_services_manager_client.cc`、`chrome/browser/metrics/BUILD.gn` | `ChromeEnabledStateProvider::IsConsentGiven()` 与 `IsReportingEnabled()` 返回 `false` |
| **Variations (Finch)** | `components/variations/service/variations_service.cc`、`components/variations/service/BUILD.gn` | `VariationsService::FetchVariationsSeed()` 直接返回，阻止远程实验配置拉取 |
| **Component Updater** | `chrome/browser/component_updater/registration.cc`、`chrome/browser/component_updater/BUILD.gn` | `RegisterComponentsForUpdate()` 仅保留 `SSLErrorAssistant`、`CRLSet`、`PKIMetadata` 与旧目录清理，跳过 AI/翻译/自动填充/安全提示/商业/扩展/Recovery 等后台组件下载 |

### 3.3 UI 入口与 WebUI 裁剪

| 模块 | 修改文件 | 修改内容 |
|---|---|---|
| **命令与快捷键** | `chrome/browser/ui/browser_command_controller.cc`、`chrome/browser/ui/BUILD.gn` | 禁用 DevTools、扩展管理/商店、密码管理/自动填充、支付方式、登录/同步、翻译、历史集群、跨设备标签页等相关 `IDC_*` 命令 |
| **应用三点菜单** | `chrome/browser/ui/toolbar/app_menu_model.cc`、`chrome/browser/ui/toolbar/BUILD.gn` | 隐藏「密码与自动填充」子菜单、「扩展程序/Skills」子菜单、「翻译」、以及「更多工具 -> 开发者工具」 |
| **macOS 原生菜单栏** | `chrome/browser/ui/cocoa/main_menu_builder.mm`、`chrome/browser/ui/cocoa/BUILD.gn` | 移除「视图」中的 Cast 投屏与开发者工具项，移除「窗口」中的「扩展程序」项 |
| **WebUI 注册表** | `chrome/browser/ui/webui/chrome_web_ui_configs.cc`、`chrome/browser/ui/webui/BUILD.gn` | 跳过注册 Glic、Actor、Contextual Tasks/Cueing、Autofill/Password Manager、Extensions、Inspect、Sync/Signin/Translate/Metrics/GCM/OptimizationGuide/Commerce/DataSharing/HistoryClusters/TabsFromOtherDevices/Cast/MediaRouter/OnDevice/PrivateAI/WebNN/Updater/WhatsNew/Feedback/Skills 等冗余 `chrome://` 页面；保留核心浏览、下载、历史、书签、设置、证书管理与 WebRTC 诊断页面 |

---

## 4. M160 特殊注意事项（静态校验发现）

在核对 M160.0.8191.0 的 `BUILD.gn` 断言后，以下三个 GN 开关在桌面端被 `assert(...)` 无条件要求为开启状态，因此**不能**在 `args.gn` 中直接设为 `false`，改由上述源码层运行时禁用：

1. `enable_supervised_users`：`chrome/browser/BUILD.gn`、`chrome/common/BUILD.gn` 存在顶层 `assert(enable_supervised_users)`。
2. `build_with_model_execution`：`chrome/browser/BUILD.gn` 无条件依赖 `//chrome/browser/ai`，后者包含 `assert(build_with_model_execution)`。
3. `enable_lens_desktop` / `enable_lens_overlay_backend`：`chrome/browser/BUILD.gn` 和 `chrome/browser/ui/BUILD.gn` 无条件依赖 `//chrome/browser/ui/lens`，后者包含 `assert(enable_lens_overlay_backend)`。

---

## 5. 构建与打包指南

### 5.1 前置条件：补齐 M160 依赖（有代理流量时执行）

由于之前 `gclient sync` 在拉完大部分 git 依赖后暂停，当前缺少 M160 对应的 CIPD 工具（如新版 `buildtools/mac/gn` 与 `third_party/cpython3`）及少量尾部仓库。开始编译前需先完成同步。

**省流建议**：在执行同步前，建议先确保 VS Code 已关闭（或设置 `"git.autofetch": false` 和 `"git.autoRepositoryDetection": false`），避免编辑器重复拉取子仓；并可在 `../.gclient` 的 `custom_deps` 中跳过不需要的超大测试/AI 仓后再执行：

```bash
gclient sync -D --no-history
```

### 5.2 快速验证：仅生成构建文件 / 仅编译 Apple Silicon (`arm64`)

```bash
# 仅验证 GN 配置与依赖检查（几秒完成）
./tools/lite_client/build_mac_universal.sh --gn-only
gn check out/LiteArm64

# 仅编译 arm64 Release（推荐先用单架构做冒烟测试）
./tools/lite_client/build_mac_universal.sh --arm64-only
```

### 5.3 正式构建：macOS Universal (`arm64` + `x64`)

```bash
./tools/lite_client/build_mac_universal.sh
```

脚本会依次完成：
1. 生成并编译 `out/LiteArm64/Chromium.app`
2. 生成并编译 `out/LiteX64/Chromium.app`
3. 调用 `chrome/installer/mac/universalizer.py` 合并为 `out/LiteUniversal/Chromium.app`
4. 使用 `lipo -info` 与 `du -sh` 输出架构信息与体积统计

> 在 Apple M4（10 核 / 24GB 内存）上，单架构 Official+LTO Release 构建约需 4～8 小时，双架构 Universal 建议夜间执行。如果仅需快速联调编译，可临时将 `args_common.gn` 中的 `is_official_build` 改为 `false`（关闭 LTO 可显著缩短链接时间与内存峰值）。

---

## 6. 验证清单

### 6.1 已完成的离线静态验证
- [x] `args_common.gn` 中全部 GN 参数均对照 M160 `.gni` 中的 `declare_args()` 核实存在
- [x] 对照 M160 `BUILD.gn` 核实所有 `assert(...)` 约束，移除会触发桌面端断言失败的参数
- [x] 所有新增 `#include "build/lite_client_buildflags.h"` 均已在对应 `BUILD.gn` 添加 `"//build:lite_client_buildflags"` 依赖
- [x] 所有修改文件的预处理条件块（`#if` / `#else` / `#endif`）与 Shell 脚本语法检查通过

### 6.2 补齐依赖并编译后的必测项（待执行）
- [ ] `gn gen out/LiteArm64 && gn gen out/LiteX64` 通过，`gn check` 无报错
- [ ] `out/LiteArm64/Chromium.app` 正常启动，网页浏览、多标签、地址栏搜索、文件下载、历史、书签正常
- [ ] **打印验证**：`Cmd + P` 正常唤起 macOS 系统原生打印对话框并能输出 PDF/打印
- [ ] **WebRTC 验证**：音视频通话页面（如 `https://webrtc.github.io/samples/`）摄像头/麦克风采集与 P2P 通话正常
- [ ] **裁剪验证**：
  - `Cmd + Option + I` / 右键「检查」无法打开 DevTools，菜单无 DevTools 入口
  - `chrome://extensions`、`chrome://password-manager`、`chrome://inspect`、`chrome://glic`、`chrome://sync-internals` 均不可访问
  - 应用菜单与 macOS 菜单栏无扩展、密码管理/自动填充、翻译、投屏入口
  - 抓包确认无 Variations / UMA / 非证书类 Component Updater 外连请求
- [ ] **体积分析**：对比基线包与裁剪包的 `.app` 体积，并用 `tools/binary_size/supersize` 生成体积报告
