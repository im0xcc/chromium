# Chromium 轻量客户端深度裁剪文档（基于 M160.0.8191.0）

- **工作分支**：`lite-client`（基于 `trim` / `fork/main` @ `1c61649f2f` 切出）
- **基线版本**：Chromium `160.0.8191.0`
- **目标平台**：macOS Universal（`arm64` + `x64`）
- **产品形态**：保留完整浏览器基础体验（标签页、地址栏、下载、历史、书签、设置），对其余可裁剪的编译参数、资源 `.pak`、macOS 预装数据、打印、WebRTC、后台服务、UI/WebUI 与非核心 Web API 做尽可能彻底的裁剪。

---

## 1. 能力裁剪矩阵

| 类别 | 功能 | 策略 | 实现方式 |
|---|---|---|---|
| **保留** | 标签页 / 地址栏 / 下载 / 历史 / 书签 / 设置 | 保留 | 默认核心能力及核心 WebUI |
| **编译期 + 运行时裁剪** | 打印（Printing / Print Preview / CUPS / 进程外打印） | GN 裁剪 + 运行时/UI/pak 全禁 | `use_cups = false`、`enable_oop_printing = false`；`prefs::kPrintingEnabled = false`、`kPrintPreviewDisabled = true`；移除菜单/快捷键、`PrintPreviewUIConfig` 与 `print_preview_resources.pak` |
| **编译期 + 运行时裁剪** | WebRTC 音视频通话 & AV1 解码 | GN 裁剪 + Web API/WebUI/pak 禁用 | `rtc_use_h264 = false`、`media_use_openh264 = false`、`rtc_enable_grpc = false`、`rtc_enable_google_benchmarks = false`、`rtc_use_catapult_histograms = false`、`enable_dav1d_decoder = false`；关闭 `GetDisplayMedia`/`MediaCapture`、WebRTC 日志、`WebRtcLogsUIConfig` 与 `webrtc_internals_resources.pak` |
| **编译期裁剪** | 专有编解码、HEVC/Dolby Vision/HLS/DTS/IAMF/AC4/JXL 与 Widevine DRM / Library CDM | GN 开关关闭 | `proprietary_codecs = false`、`ffmpeg_branding = "Chromium"`、`enable_widevine = false`、`enable_library_cdms = false`、`enable_jxl_decoder = false` 等 |
| **编译期裁剪** | mDNS / Service Discovery / Cast Media Remoting / Reporting / VR / OpenXR / Paint Preview / BiDi Mapper / Chrome Notifications / Downgrade / Updater / Compute Pressure / Kerberos / WebNN Runtime / Shape Detection / Enterprise Local Analysis & Proxy / WebUI V8 Code Cache / PDF Save to Drive | GN 开关关闭 | 见 `tools/lite_client/args_common.gn`（已通过 `arm64` + `x64` 实机 `gn gen` 校验） |
| **资源与打包裁剪** | DevTools 前端 `.pak`（`devtools_resources.pak`）、70+ 个冗余功能/内部调试 WebUI `.pak`、200+ 个非目标 `.lproj` 语言包、macOS 预装 MEI/IWA 数据 | `chrome_paks.gni` / `resources/BUILD.gn` / `chrome/BUILD.gn` / `locales.gni`（`shipped_pak_locales`）排除 | **实测** `resources.pak` 从 **35 MB → 9.9 MB（-72%）**；语言包从 **50 MB（228 个 `.lproj`）→ 1.16 MB（仅 `en` + `zh_CN` 2 个，-97.7%）** |
| **源码功能裁剪** | 扩展（Extensions）、DevTools、PDF 内置查看（改为外部打开）、Safe Browsing、Compose、密码管理、自动填充、Google 登录/同步、翻译、Glic(Gemini)、Lens、Cast(Media Router)、阅读模式、Optimization Guide、Segmentation Platform、Commerce/购物优惠、History Clusters | `BUILDFLAG(IS_LITE_CLIENT)` 运行时/默认值禁用 + UI/WebUI 隐藏 | 详见第 3 节清单（全部 29 个修改目标均已通过 Clang Official Release `-Werror` 实机编译） |
| **隐私与后台网络裁剪** | UMA/UKM 遥测、Variations(Finch) 实验拉取、Domain Reliability 上报、Network Time 定时查询、冗余后台 Component Updater | `BUILDFLAG(IS_LITE_CLIENT)` 源码短路 | 仅保留证书/TLS 安全组件（`SSLErrorAssistant`、`CRLSet`、`PKIMetadata`） |
| **Web API 裁剪** | 广告追踪（Topics/AttributionReporting/FencedFrames）、身份/支付（FedCM/WebOTP/PaymentRequest/DigitalGoods）、专用硬件与非核心能力（WebUSB/WebBluetooth/WebHID/Serial/WebNFC/WebXR/ComputePressure/Presentation/SpeechRecognition/ShapeDetection/EyeDropper） | `content/child/runtime_features.cc` 统一关闭 | 保留全部现代核心 Web 标准、打印与 WebRTC API |

---

## 2. 架构设计：统一 `is_lite_client` 裁剪开关

所有资源、打包和源码级裁剪均通过单一 GN 参数 `is_lite_client` 与对应 C++ 宏 `BUILDFLAG(IS_LITE_CLIENT)` 统一开关控制：

1. **`build/config/lite_client.gni`**：声明 GN 参数 `is_lite_client`（默认 `false`）与 `lite_client_locales`（默认 `["en-US", "zh-CN"]`）。
2. **`build/BUILD.gn`**：定义 `buildflag_header("lite_client_buildflags")`，生成 `#include "build/lite_client_buildflags.h"`。
3. **`tools/lite_client/args_common.gn`**：集中管理 L0（发布/符号/V8/LTO 优化）+ L1（官方 GN 功能开关）+ `is_lite_client = true`，由 `args_mac_arm64.gn` 与 `args_mac_x64.gn` 导入。

---

## 3. 完整修改清单

### 3.1 构建配置、资源 `.pak` 与 macOS 打包层

| 文件 | 变更类型 | 说明 |
|---|---|---|
| `build/config/lite_client.gni` | 新增 | 声明 `is_lite_client` 与 `lite_client_locales` |
| `build/BUILD.gn` | 修改 | 导入 `lite_client.gni`，新增 `buildflag_header("lite_client_buildflags")` |
| `build/config/locales.gni` | 修改 | 保持 `platform_pak_locales` 不变以满足 GRIT `--assert-output-file-list` 校验，新增 `shipped_pak_locales` 与 `shipped_locales_as_apple_outputs`，`is_lite_client = true` 时仅打包 `en-US`、`zh-CN` |
| `chrome/browser/resources/BUILD.gn` | 修改 | 在 `dev_ui_paks` 中跳过打包体积最大的 `devtools_resources.pak` 及 34 个已裁掉的内部调试 `.pak`（保留 `webrtc_internals`、`net_internals`、`download_internals`、`gpu`、`media_internals` 等核心诊断页） |
| `chrome/chrome_paks.gni` | 修改 | `chrome_repack_locales` 改用 `shipped_pak_locales` / `shipped_locales_as_apple_outputs`；`chrome_repack_percent` 与 `chrome_extra_paks` 跳过打包 50+ 个已裁剪功能/WebUI `.pak` |
| `chrome/BUILD.gn` | 修改 | 为 `cdm_paths.gni` 补齐 `if (enable_library_cdms)` 守卫；macOS `chrome_app_strings` 改用 `shipped_pak_locales`；`chrome_framework` 跳过打包 `mei_preload` 与 `isolated_web_apps/key_distribution/preload`；`chrome_dll` 跳过 `blink_devtools_frontend_resources` |
| `base/process/launch_mac.cc`、`base/process/process_metrics_apple.mm`、`skia/ext/skia_utils_mac.mm`、`ui/display/mac/screen_utils_mac.mm`、`chrome/browser/ui/views/frame/browser_native_widget_mac.mm`、`components/remote_cocoa/app_shim/native_widget_ns_window_bridge.mm`、`ui/accelerated_widget_mac/ca_renderer_layer_tree.mm`、`device/fido/mac/icloud_keychain_sys.mm` | 修改 | 兼容本机 Xcode 16.4（macOS 15.5 SDK）缺少 macOS 26/26.2 新符号（`posix_spawn_file_actions_addchdir`、`HOST_VM_INFO64_REV2_COUNT`、`kCGImageByteOrder32Host`、`NSScreen.CGDirectDisplayID`、`NSGlassEffectView`、`CALayer.contentsHeadroom`、`isDeviceConfiguredForPasskeys`）的条件守卫 |
| `tools/lite_client/args_common.gn` | 新增 | 共享 GN 参数（90+ 项发布优化与功能裁剪参数，已逐项核实 M160 `declare_args` 与 `assert`） |
| `tools/lite_client/args_mac_arm64.gn` | 新增 | macOS Apple Silicon (`arm64`) GN 配置 |
| `tools/lite_client/args_mac_x64.gn` | 新增 | macOS Intel (`x64`) GN 配置 |
| `tools/lite_client/build_mac_universal.sh` | 新增 | 一键构建脚本（支持 `--gn-only`、`--arm64-only` 及默认 `arm64 + x64` 编译并调用 `chrome/installer/mac/universalizer.py` 合并 Universal `.app`） |

### 3.2 核心功能、AI/ML 与后台网络源码裁剪（均受 `BUILDFLAG(IS_LITE_CLIENT)` 控制）

| 模块 | 修改文件 | 修改内容 |
|---|---|---|
| **Printing 打印禁用** | `chrome/browser/profiles/profile_impl.cc`、`chrome/browser/profiles/BUILD.gn`、`chrome/browser/ui/browser_command_controller.cc`、`chrome/browser/ui/toolbar/app_menu_model.cc`、`chrome/browser/ui/cocoa/main_menu_builder.mm` | `kPrintingEnabled = false`、`kPrintPreviewDisabled = true`；禁用 `IDC_PRINT` / `IDC_BASIC_PRINT` 与菜单入口；跳过 `print_preview_resources.pak` 与 `PrintPreviewUIConfig` |
| **WebRTC 裁剪** | `chrome/browser/ui/browser_ui_prefs.cc`、`chrome/browser/ui/webui/chrome_web_ui_configs.cc`、`chrome/browser/resources/BUILD.gn`、`content/child/runtime_features.cc` | 关闭 `kWebRtcTextLogCollectionAllowed`、`WebRtcLogsUIConfig`、`webrtc_internals_resources.pak`、`GetDisplayMedia`、`MediaCapture`；GN 侧关闭 OpenH264 / gRPC / benchmarks / dav1d |
| **DevTools** | `chrome/browser/devtools/devtools_window.cc`、`chrome/browser/devtools/BUILD.gn` | `DevToolsWindow::AllowDevToolsFor()` 两个重载直接返回 `false` |
| **Extensions** | `chrome/browser/extensions/chrome_extension_system.cc`、`chrome/browser/extensions/BUILD.gn` | `ChromeExtensionSystem::Shared::Init()` 强制 `extensions_enabled = false` 且 `autoupdate_enabled = false` |
| **PDF 外部打开** | `chrome/browser/plugins/plugin_prefs_factory.cc`、`chrome/browser/plugins/BUILD.gn` | `prefs::kPluginsAlwaysOpenPdfExternally` 默认设为 `true`（关闭内置 PDF 查看，改为下载/系统预览打开） |
| **Safe Browsing** | `components/safe_browsing/core/common/safe_browsing_prefs.cc`、`components/safe_browsing/core/common/BUILD.gn` | `prefs::kSafeBrowsingEnabled` 默认设为 `false` |
| **Compose** | `components/compose/core/browser/compose_features.cc`、`components/compose/core/browser/BUILD.gn` | `kComposeEligible`、`kEnableComposeSavedStateNudge`、`kEnableComposeProactiveNudge` 默认关闭 |
| **Password Manager** | `components/password_manager/core/browser/password_manager.cc`、`components/password_manager/core/browser/BUILD.gn` | `kCredentialsEnableService`、`kCredentialsEnableAutosignin`、`kCredentialsEnablePasskeys`、`kAutomatedPasswordChangeEnabled` 默认设为 `false` |
| **Autofill** | `components/autofill/core/common/autofill_prefs.cc`、`components/autofill/core/common/BUILD.gn` | 地址、信用卡、CVC、优惠券、邮箱验证与全部 `AutofillAi*` 偏好默认设为 `false` |
| **Google Sign-in** | `components/signin/internal/identity_manager/primary_account_manager.cc`、`components/signin/internal/identity_manager/BUILD.gn` | `prefs::kSigninAllowed` 默认设为 `false` |
| **Sync** | `components/sync/base/command_line_switches.cc`、`components/sync/base/BUILD.gn` | `syncer::IsSyncAllowedByFlag()` 直接返回 `false` |
| **Translate** | `chrome/browser/ui/browser_ui_prefs.cc`、`chrome/browser/ui/BUILD.gn` | `translate::prefs::kOfferTranslateEnabled` 默认设为 `false` |
| **Glic (Gemini)** | `chrome/browser/glic/public/glic_enabling.cc`、`chrome/browser/glic/BUILD.gn` | `GlicGlobalEnabling::IsEnabledByGlobalCriteria()` 直接返回 `false` |
| **Google Lens** | `components/lens/lens_features.cc`、`components/lens/BUILD.gn` | `lens::features::kLensOverlay` 默认改为 `FEATURE_DISABLED_BY_DEFAULT` |
| **Media Router / Cast** | `chrome/browser/media/router/media_router_feature.cc`、`chrome/browser/media/router/BUILD.gn` | `MediaRouterEnabled()` 直接返回 `false` |
| **Optimization Guide / 端侧 AI** | `components/optimization_guide/core/optimization_guide_features.cc`、`components/optimization_guide/core/BUILD.gn` | `kOptimizationHints`、`kOptimizationTargetPrediction`、`kPageTextExtraction`、`kOptimizationGuideFetchingForSRP`、`kModelQualityLogging`、`kOptimizationGuideModelExecution` 默认全部关闭 |
| **Segmentation Platform** | `components/segmentation_platform/public/features.cc`、`components/segmentation_platform/public/BUILD.gn` | `kSegmentationPlatformFeature`、`kSegmentationPlatformUkmEngine`、`kSegmentationPlatformAdaptiveToolbarV2Feature`、`kSegmentationPlatformLowEngagementFeature`、`kShoppingUserSegmentFeature`、`kSegmentationPlatformSearchUser`、`kSegmentationPlatformDeviceSwitcher` 默认关闭 |
| **Commerce / 购物优惠** | `components/commerce/core/commerce_feature_list.cc`、`components/commerce/core/BUILD.gn` | `kCommerceAllowOnDemandBookmarkUpdates`、`kDiscountDialogAutoPopupBehaviorSetting`、`kPriceTrackingSubscriptionServiceLocaleKey`、`kRetailCoupons` 默认关闭 |
| **History Clusters** | `components/history_clusters/core/features.cc`、`components/history_clusters/core/BUILD.gn` | `kJourneysImages`、`kSearchesFindUngroupedVisits` 默认关闭 |
| **阅读模式 (Read Anything)** | `ui/accessibility/accessibility_features.cc`、`ui/accessibility/BUILD.gn` | `kReadAnythingOmniboxChip`、`kReadAnythingWithReadability` 默认关闭 |
| **Metrics 遥测** | `chrome/browser/metrics/chrome_metrics_services_manager_client.cc`、`chrome/browser/metrics/BUILD.gn` | `ChromeEnabledStateProvider::IsConsentGiven()` 与 `IsReportingEnabled()` 返回 `false` |
| **Variations (Finch)** | `components/variations/service/variations_service.cc`、`components/variations/service/BUILD.gn` | `VariationsService::FetchVariationsSeed()` 短路返回 |
| **Network Time 查询** | `components/network_time/network_time_tracker.cc`、`components/network_time/BUILD.gn` | `kNetworkTimeServiceQuerying` 默认改为 `FEATURE_DISABLED_BY_DEFAULT` |
| **Domain Reliability** | `chrome/browser/domain_reliability/service_factory.cc`、`chrome/browser/domain_reliability/BUILD.gn` | `ShouldCreateService()` 直接返回 `false` |
| **Component Updater** | `chrome/browser/component_updater/registration.cc`、`chrome/browser/component_updater/BUILD.gn` | 仅保留 `SSLErrorAssistant`、`CRLSet`、`PKIMetadata` 与旧目录清理，跳过所有非安全类后台组件注册 |

### 3.3 UI、WebUI 与 Blink Web API 裁剪

| 模块 | 修改文件 | 修改内容 |
|---|---|---|
| **命令与快捷键** | `chrome/browser/ui/browser_command_controller.cc`、`chrome/browser/ui/BUILD.gn` | 禁用 DevTools、扩展管理/商店、密码管理/自动填充、`IDC_VIEW_PASSWORDS`、登录/同步、翻译、历史集群、跨设备标签页、评论侧边栏、阅读模式、Tips/What's New、Management、Beta 论坛等命令 |
| **应用三点菜单** | `chrome/browser/ui/toolbar/app_menu_model.cc`、`chrome/browser/ui/toolbar/BUILD.gn` | 隐藏「密码与自动填充」、「扩展程序/Skills」、「翻译」、「更多工具 -> 开发者工具」 |
| **macOS 原生菜单栏** | `chrome/browser/ui/cocoa/main_menu_builder.mm`、`chrome/browser/ui/cocoa/BUILD.gn` | 移除「视图」中的 Cast 投屏与 DevTools 项、「窗口」中的「扩展程序」项 |
| **Trusted WebUI** | `chrome/browser/ui/webui/chrome_web_ui_configs.cc`、`chrome/browser/ui/webui/BUILD.gn` | 跳过注册 60+ 个非核心 `chrome://` 页面；保留浏览、下载、历史、书签、设置、证书查看/管理、网络诊断与 WebRTC 诊断页 |
| **Untrusted WebUI** | `chrome/browser/ui/webui/chrome_untrusted_web_ui_configs.cc` | `RegisterChromeUntrustedWebUIConfigs()` 直接短路返回，跳过注册所有桌面端 `chrome-untrusted://` 页面（Lens/Glic/Compose/ReadAnything/DataSharing/AI Overlay/DrivePicker/MicrosoftAuth/BidiMapper） |
| **Blink Web API** | `content/child/runtime_features.cc`、`content/child/BUILD.gn` | 关闭 20 项非核心 Web API：`TopicsAPI`、`AttributionReporting`、`FencedFrames`、`WebUSB`、`WebBluetooth`、`WebHID`、`Serial`、`WebNFC`、`WebXR`、`ComputePressure`、`Presentation`、`PaymentRequest`、`FedCm`、`WebOTP`、`ScriptedSpeechRecognition`、`BarcodeDetector`、`FaceDetector`、`TextDetector`、`EyeDropperAPI`、`DigitalGoods`（保留核心 Web 标准、打印与 WebRTC） |

---

## 4. M160 静态核实出的桌面端约束

对照 M160.0.8191.0 的 `BUILD.gn` 断言，以下 4 个 GN 开关在桌面端编译期存在无条件 `assert` 或硬耦合，不能直接设为 `false`，均已改用上述运行时 + 资源 `.pak` 裁剪方案：

1. `enable_supervised_users`：`chrome/browser/BUILD.gn`、`chrome/common/BUILD.gn` 顶层无条件 `assert(enable_supervised_users)`。
2. `build_with_model_execution`：`chrome/browser/BUILD.gn` 无条件依赖 `//chrome/browser/ai`（其内含 `assert(build_with_model_execution)`）。
3. `enable_lens_desktop` / `enable_lens_overlay_backend`：`chrome/browser/BUILD.gn` 与 `chrome/browser/ui/BUILD.gn` 无条件依赖 `//chrome/browser/ui/lens`（其内含 `assert(enable_lens_overlay_backend)`）。
4. `enable_extensions` / `enable_guest_view`：桌面版 `//chrome/browser` 与扩展子系统深度耦合，且 `extensions/BUILD.gn` 断言 `!enable_extensions || enable_guest_view`。当前已彻底关闭扩展运行时、自动更新、UI 入口、WebUI 与扩展 WebUI 资源包。

---

## 5. 构建与打包指南

### 5.1 前置条件：补齐 M160 依赖（有代理流量时执行）

由于之前 `gclient sync` 在更新 CIPD 工具（新版 `buildtools/mac/gn` 与 `third_party/cpython3`）前暂停，编译前需先完成同步。执行前请关闭 VS Code（或关闭 `git.autofetch` 与 `git.autoRepositoryDetection`），避免编辑器重复消耗流量：

```bash
gclient sync -D --no-history
```

### 5.2 快速验证与单架构编译 (`arm64`)

```bash
# 1. 验证 GN 生成与头文件依赖检查
./tools/lite_client/build_mac_universal.sh --gn-only
gn check out/LiteArm64

# 2. 先编译单架构 arm64 做功能与体积验证
./tools/lite_client/build_mac_universal.sh --arm64-only
```

### 5.3 正式构建 macOS Universal (`arm64` + `x64`)

```bash
./tools/lite_client/build_mac_universal.sh
```

产出路径：`out/LiteUniversal/Chromium.app`（脚本会自动调用 `chrome/installer/mac/universalizer.py` 合并双架构并用 `lipo -info` 校验）。

> 在 Apple M4（10 核 / 24GB 内存）上，单架构 Official+LTO Release 构建约 4～8 小时，双架构 Universal 建议夜间执行。开发联调阶段可临时将 `tools/lite_client/args_common.gn` 中的 `is_official_build` 设为 `false` 以跳过 LTO 加速链接。

---

## 6. 验证清单

### 6.1 已完成的实机验证（2026-12-25）
- [x] `gclient sync -D --no-history` 完成 M160 全部依赖与 115 个 hooks 同步
- [x] `./tools/lite_client/build_mac_universal.sh --gn-only`：`out/LiteArm64`（37,205 目标）与 `out/LiteX64`（46,424 目标）均 0 错误通过
- [x] `gn check out/LiteArm64`：所有本次修改文件 0 依赖/头文件报错
- [x] `autoninja -C out/LiteArm64` 实机编译全部 **29 个修改的 C++/Obj-C++ 目标文件**（Official Release + ThinLTO + `-Werror`）：0 错误、0 警告全部编过
- [x] `autoninja -C out/LiteArm64 chrome:packed_resources` 实机资源打包成功，**实测体积对比**（vs `out/Default`）：
  - `resources.pak`：**35 MB → 9.9 MB（减少 71.7%，省 25.1 MB）**
  - 语言包：`228` 个 `.lproj`（**50 MB**）→ 仅 `en.pak`（577 KB）+ `zh_CN.pak`（586 KB）= **1.16 MB（减少 97.7%，省 ~49 MB）**
  - 仅资源与语言包合计实测直接减重 **~74 MB**

### 6.2 完整打包与运行时必测项（待执行）
- [ ] 全量编译 `out/LiteArm64/Chromium.app`（`./tools/lite_client/build_mac_universal.sh --arm64-only`）与 Universal 包（`./tools/lite_client/build_mac_universal.sh`）
- [ ] 基础浏览体验（多标签、地址栏、下载、历史、书签、设置）正常
- [ ] **打印验证**：`Cmd + P` 正常打印
- [ ] **WebRTC 验证**：音视频采集与 P2P 音视频通话正常，`chrome://webrtc-internals` 可用
- [ ] **裁剪验证**：DevTools/扩展/密码管理/自动填充/登录同步/翻译/Glic/Lens/Cast/阅读模式/Safe Browsing/Compose 均不触发；被裁 `chrome://` 与 `chrome-untrusted://` 不可访问；已裁 Web API 不可用；抓包确认无 Variations/UMA/DomainReliability/NetworkTime 外连请求
- [ ] **整包体积对比**：对比标准 Release `.app` 与裁剪后 `.app` 的总体积
