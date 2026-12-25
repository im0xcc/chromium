# Chromium 轻量客户端深度裁剪文档（基于 M160.0.8191.0）

- **工作分支**：`lite-client`（基于 `trim` / `fork/main` @ `1c61649f2f` 切出）
- **产品名称与标识**：**Aether**（`Aether.app` / `Aether Framework.framework` / `Aether Helper.app`，Bundle ID：`com.im0xcc.aether`，数据目录：`~/Library/Application Support/Aether`）
- **基线版本**：Chromium `160.0.8191.0`（V8 `16.0.138`）
- **目标平台**：macOS Universal（`arm64` + `x64`）
- **产品形态**：保留完整浏览器基础体验（标签页、地址栏、下载、历史、书签、设置、TLS/证书校验），对其余可裁剪的编译参数、资源 `.pak`、语言包、macOS 预装数据、打印、WebRTC、后台服务、UI/WebUI 与非核心 Web API 做尽可能彻底的裁剪。

---

## 1. 能力裁剪矩阵

| 类别 | 功能 | 策略 | 实现方式 |
|---|---|---|---|
| **保留** | 标签页 / 地址栏 / 下载 / 历史 / 书签 / 设置 / TLS 证书校验 | 保留 | 默认核心能力及核心 WebUI |
| **编译期 + 运行时裁剪** | 打印（Printing / Print Preview / 进程外打印） | GN 裁剪 + 运行时/UI/pak 全禁 | `enable_oop_printing = false`；`prefs::kPrintingEnabled = false`、`kPrintPreviewDisabled = true`；移除 `IDC_PRINT`/`IDC_BASIC_PRINT` 菜单与快捷键、跳过 `PrintPreviewUIConfig` 与 `print_preview_resources.pak` |
| **编译期 + 运行时裁剪** | WebRTC 音视频通话 & AV1 解码 | GN 裁剪 + Web API/WebUI/pak 禁用 | `rtc_use_h264 = false`、`media_use_openh264 = false`、`rtc_enable_grpc = false`、`rtc_enable_google_benchmarks = false`、`rtc_use_catapult_histograms = false`、`enable_dav1d_decoder = false`；关闭 `GetDisplayMedia`/`MediaCapture`、WebRTC 日志、`WebRtcLogsUIConfig` 与 `webrtc_internals_resources.pak` |
| **编译期裁剪** | 专有编解码、HEVC/Dolby Vision/HLS/DTS/IAMF/AC4/JXL 与 Widevine DRM / Library CDM | GN 开关关闭 | `proprietary_codecs = false`、`ffmpeg_branding = "Chromium"`、`enable_widevine = false`、`enable_library_cdms = false`、`enable_jxl_decoder = false` 等 |
| **编译期裁剪** | mDNS / Service Discovery / Cast Media Remoting / Reporting / VR / OpenXR / Paint Preview / BiDi Mapper / Chrome Notifications / Downgrade / Updater / Compute Pressure / Kerberos / WebNN Runtime / Shape Detection / Enterprise Local Analysis & Proxy / Bound Session Credentials / WebUI V8 Code Cache / PDF Save to Drive | GN 开关关闭 | 见 `tools/lite_client/args_common.gn`（已通过 `arm64` + `x64` 实机 `gn gen` 及 `arm64` 全量编链校验） |
| **资源与打包裁剪** | DevTools 前端 `.pak`（`devtools_resources.pak`）、80+ 个冗余功能/内部调试 WebUI `.pak`（含 `print_preview_resources.pak`、`webrtc_internals_resources.pak`）、226 个非目标 `.lproj` 语言包、macOS 预装 MEI/IWA 数据 | `chrome_paks.gni` / `resources/BUILD.gn` / `chrome/BUILD.gn` / `locales.gni`（`shipped_pak_locales`）排除 | **实测** `resources.pak`：**35 MB → 9.7 MB（-72.3%）**；语言包：**50 MB（228 个 `.lproj`）→ 1.16 MB（仅 `en` + `zh_CN` 2 个，-97.7%）** |
| **源码功能裁剪** | 扩展（Extensions 及默认组件扩展）、DevTools、PDF 内置查看（改为外部打开）、Safe Browsing、Compose、密码管理、自动填充、Google 登录/同步、翻译、Glic(Gemini)、Lens、Cast(Media Router)、阅读模式、Optimization Guide、Segmentation Platform、Commerce/购物优惠、History Clusters | `BUILDFLAG(IS_LITE_CLIENT)` 运行时/默认值禁用 + UI/WebUI 隐藏 | 详见第 3 节清单 |
| **隐私与后台网络裁剪** | UMA/UKM 遥测、Variations(Finch) 实验拉取、Domain Reliability 上报、Network Time 定时查询、冗余后台 Component Updater | `BUILDFLAG(IS_LITE_CLIENT)` 源码短路 | 仅保留证书/TLS 安全组件（`SSLErrorAssistant`、`CRLSet`、`PKIMetadata`） |
| **Web API 裁剪** | 广告追踪（Topics/AttributionReporting/FencedFrames）、身份/支付（FedCM/WebOTP/PaymentRequest/DigitalGoods）、媒体捕获（GetDisplayMedia/MediaCapture）、专用硬件与非核心能力（WebUSB/WebBluetooth/WebHID/Serial/WebNFC/WebXR/ComputePressure/Presentation/SpeechRecognition/ShapeDetection/EyeDropper） | `content/child/runtime_features.cc` 统一关闭 | 保留全部现代核心 Web 标准（DOM/Fetch/Canvas/WebGL/ES 等），共禁用 22 项非核心 Web API |

---

## 2. 架构设计：统一 `is_lite_client` 裁剪开关

所有资源、打包和源码级裁剪均通过单一 GN 参数 `is_lite_client` 与对应 C++ 宏 `BUILDFLAG(IS_LITE_CLIENT)` 统一开关控制：

1. **`build/config/lite_client.gni`**：声明 GN 参数 `is_lite_client`（默认 `false`）与 `lite_client_locales`（默认 `["en-US", "zh-CN"]`）。
2. **`build/BUILD.gn`**：定义 `buildflag_header("lite_client_buildflags")`，生成 `#include "build/lite_client_buildflags.h"`。
3. **`tools/lite_client/args_common.gn`**：集中管理 L0（发布/符号/V8/ThinLTO 优化）+ L1（官方 GN 功能开关）+ `is_lite_client = true`，由 `args_mac_arm64.gn` 与 `args_mac_x64.gn` 导入。

---

## 3. 完整修改清单

### 3.1 构建配置、资源 `.pak` 与 macOS 打包层

| 文件 | 变更类型 | 说明 |
|---|---|---|
| `build/config/lite_client.gni` | 新增 | 声明 `is_lite_client` 与 `lite_client_locales` |
| `build/BUILD.gn` | 修改 | 导入 `lite_client.gni`，新增 `buildflag_header("lite_client_buildflags")` |
| `build/config/locales.gni` | 修改 | 保持 `platform_pak_locales` 不变以满足 GRIT `--assert-output-file-list` 校验，新增 `shipped_pak_locales` 与 `shipped_locales_as_apple_outputs`，`is_lite_client = true` 时仅打包 `en-US`、`zh-CN` |
| `chrome/browser/resources/BUILD.gn` | 修改 | 在 `dev_ui_paks` 中跳过打包体积最大的 `devtools_resources.pak` 以及 35 个已裁掉的内部调试 `.pak`（含 `webrtc_internals_resources.pak`；保留 `net_internals`、`download_internals`、`gpu`、`media_internals` 等核心诊断页） |
| `chrome/chrome_paks.gni` | 修改 | `chrome_repack_locales` 改用 `shipped_pak_locales` / `shipped_locales_as_apple_outputs`；`chrome_repack_percent` 与 `chrome_extra_paks` 跳过打包 50+ 个已裁剪功能/WebUI `.pak`（含 `print_preview_resources.pak`） |
| `chrome/BUILD.gn` | 修改 | 为 `cdm_paths.gni` 补齐 `if (enable_library_cdms)` 守卫；macOS `chrome_app_strings` 改用 `shipped_pak_locales`；`chrome_framework` 跳过打包 `mei_preload` 与 `isolated_web_apps/key_distribution/preload`；`chrome_dll` 跳过 `blink_devtools_frontend_resources` |
| `tools/lite_client/args_common.gn` | 新增 | 共享 GN 参数（90+ 项发布优化与功能裁剪参数，已逐项核实 M160 `declare_args` 与 `assert`；关闭 `use_clang_modules` 与 `use_unified_system_module` 兼容 Xcode 16.4 SDK） |
| `tools/lite_client/args_mac_arm64.gn` | 新增 | macOS Apple Silicon (`arm64`) GN 配置 |
| `tools/lite_client/args_mac_x64.gn` | 新增 | macOS Intel (`x64`) GN 配置 |
| `tools/lite_client/build_mac_universal.sh` | 新增 | 一键构建脚本（支持 `--gn-only`、`--arm64-only` 及默认 `arm64 + x64` 编译并调用 `chrome/installer/mac/universalizer.py` 合并 Universal `.app`；默认 `JOBS=6` 适配 24 GB 内存环境，可通过 `JOBS=N` 覆盖） |
| `tools/lite_client/update_icons.swift`、`tools/lite_client/icon_source/*` | 新增 | 零依赖 macOS 全量图标替换脚本（调用 CoreGraphics/CoreText/`iconutil`/`xcrun actool`），从单一 1024×1024 主图一键生成并替换全部 5 层共 38 个图标文件（自动从 `BRANDING` 读取品牌名渲染横版文字 Logo） |
| `tools/lite_client/rebrand_strings.py` | 新增 | 借助 Chromium 原生 GRIT 解析器批量更名 `.grd` 与 `zh-CN.xtb` 文案并自动重映射消息指纹 ID，防止中文界面回退英文 |
| `chrome/app/theme/chromium/BRANDING`、`chrome/app/app-Info.plist`、`chrome/app/chromium_strings.grd`、`chrome/app/resources/chromium_strings_zh-CN.xtb`、`components/components_chromium_strings.grd`、`components/strings/components_chromium_strings_zh-CN.xtb` | 修改 | 彻底更名为 **Aether**（`com.im0xcc.aether`、`CrProductDirName = Aether`、`Aether.app` / `Aether Framework` / `Aether Helper`、全部 542 条中英文 UI/系统权限文案与 `InfoPlist.strings`） |
| `chrome/app/theme/chromium/mac/{app.icns,Assets.car,Assets.xcassets/*}`、`chrome/app/theme/chromium/product_logo*`、`chrome/app/theme/default_{100,200}_percent/chromium/*`、`components/resources/default_{100,200}_percent/chromium/*`、`components/vector_icons/chromium/{product,product_refresh}.icon`、`chrome/app/vector_icons/chrome_product.icon` | 修改 | 全量 5 层程序图标替换（Dock/Finder/Alerts Helper 系统图标、UI 1x/2x 位图、状态栏单色模板图标、`chrome://version` 大 Logo 与内置页 Favicon、SVG 及 Skia `.icon` 矢量图标） |

### 3.2 核心功能、AI/ML 与后台网络源码裁剪（均受 `BUILDFLAG(IS_LITE_CLIENT)` 控制）

| 模块 | 修改文件 | 修改内容 |
|---|---|---|
| **Printing 打印禁用** | `chrome/browser/profiles/profile_impl.cc`、`chrome/browser/profiles/BUILD.gn`、`chrome/browser/ui/browser_command_controller.cc`、`chrome/browser/ui/toolbar/app_menu_model.cc`、`chrome/browser/ui/cocoa/main_menu_builder.mm` | `kPrintingEnabled = false`、`kPrintPreviewDisabled = true`；禁用 `IDC_PRINT` / `IDC_BASIC_PRINT` 与菜单入口；跳过 `print_preview_resources.pak` 与 `PrintPreviewUIConfig` |
| **WebRTC 裁剪** | `chrome/browser/ui/browser_ui_prefs.cc`、`chrome/browser/ui/webui/chrome_web_ui_configs.cc`、`chrome/browser/resources/BUILD.gn`、`content/child/runtime_features.cc` | 关闭 `kWebRtcTextLogCollectionAllowed`、`WebRtcLogsUIConfig`、`webrtc_internals_resources.pak`、`GetDisplayMedia`、`MediaCapture`；GN 侧关闭 OpenH264 / gRPC / benchmarks / dav1d |
| **DevTools** | `chrome/browser/devtools/devtools_window.cc`、`chrome/browser/devtools/BUILD.gn` | `DevToolsWindow::AllowDevToolsFor()` 两个重载直接返回 `false` |
| **Extensions** | `chrome/browser/extensions/chrome_extension_system.cc`、`chrome/browser/extensions/BUILD.gn` | `ChromeExtensionSystem::Shared::Init()` 强制 `extensions_enabled = false` 且 `autoupdate_enabled = false`，并跳过 `AddDefaultComponentExtensions()` 避免加载已剥离清单的默认组件扩展 |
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
| **命令与快捷键** | `chrome/browser/ui/browser_command_controller.cc`、`chrome/browser/ui/BUILD.gn` | 禁用打印（`IDC_PRINT`/`IDC_BASIC_PRINT`）、DevTools、扩展管理/商店、密码管理/自动填充、`IDC_VIEW_PASSWORDS`、登录/同步、翻译、历史集群、跨设备标签页、评论侧边栏、阅读模式、Tips/What's New、Management、Beta 论坛等命令 |
| **应用三点菜单** | `chrome/browser/ui/toolbar/app_menu_model.cc`、`chrome/browser/ui/toolbar/BUILD.gn` | 隐藏「打印」、「密码与自动填充」、「扩展程序/Skills」、「翻译」、「更多工具 -> 开发者工具」 |
| **macOS 原生菜单栏** | `chrome/browser/ui/cocoa/main_menu_builder.mm`、`chrome/browser/ui/cocoa/BUILD.gn` | 移除「文件 -> 打印」、「视图」中的 Cast 投屏与 DevTools 项、「窗口」中的「扩展程序」项 |
| **Trusted WebUI** | `chrome/browser/ui/webui/chrome_web_ui_configs.cc`、`chrome/browser/ui/webui/BUILD.gn` | 跳过注册 60+ 个非核心 `chrome://` 页面（含 `PrintPreviewUIConfig`、`WebRtcLogsUIConfig`）；保留浏览、下载、历史、书签、设置、证书查看/管理与核心网络诊断页 |
| **Untrusted WebUI** | `chrome/browser/ui/webui/chrome_untrusted_web_ui_configs.cc` | `RegisterChromeUntrustedWebUIConfigs()` 直接短路返回，跳过注册所有桌面端 `chrome-untrusted://` 页面（Lens/Glic/Compose/ReadAnything/DataSharing/AI Overlay/DrivePicker/MicrosoftAuth/BidiMapper） |
| **Blink Web API** | `content/child/runtime_features.cc`、`content/child/BUILD.gn` | 关闭 22 项非核心 Web API：`TopicsAPI`、`AttributionReporting`、`FencedFrames`、`WebUSB`、`WebBluetooth`、`WebHID`、`Serial`、`WebNFC`、`WebXR`、`ComputePressure`、`Presentation`、`PaymentRequest`、`FedCm`、`WebOTP`、`ScriptedSpeechRecognition`、`BarcodeDetector`、`FaceDetector`、`TextDetector`、`EyeDropperAPI`、`DigitalGoods`、`GetDisplayMedia`、`MediaCapture` |

### 3.4 上游裁剪开关缺漏守卫修复 & Xcode 16.4 (macOS 15.5 SDK) 兼容修复

在开启极端裁剪参数并基于本机 Xcode 16.4（`MacOSX15.5.sdk`）进行全量编译、链接与实机启动验证过程中，补齐了以下上游缺失的条件编译守卫与运行时空指针保护：

| 触发原因 | 修改文件 | 修复内容 |
|---|---|---|
| `enterprise_proxy = false` | `chrome/browser/enterprise/net/{enterprise_network_auth_service_factory.cc,enterprise_proxy_error_service_factory.cc,enterprise_proxy_service_factory.cc,proxy_error_utils.cc}`、`chrome/browser/net/proxy_service_factory.cc`、`chrome/browser/ui/login/http_auth_coordinator.cc`、`components/enterprise/net/content/enterprise_proxy_tab_helper.{h,cc}`、`components/proxy_config/{pref_proxy_config_tracker_impl.cc,proxy_override_rules_policy_handler.cc,proxy_prefs_utils.cc}` | 为所有调用处补齐 `BUILDFLAG(ENTERPRISE_PROXY)` 守卫，彻底剔除企业代理组件 |
| `enable_bound_session_credentials = false` | `chrome/browser/about_flags.cc`、`chrome/browser/global_features.cc`、`chrome/browser/metrics/chrome_browser_main_extra_parts_metrics.cc`、`chrome/browser/net/profile_network_context_service.cc`、`chrome/browser/ui/webui/unexportable_keys_internals/unexportable_keys_internals_ui.cc` | 补齐 `BUILDFLAG(ENABLE_BOUND_SESSION_CREDENTIALS)` 守卫，消除未定义符号 |
| `enable_media_remoting = false` | `chrome/browser/media/router/mojo/media_router_desktop.cc` | 为 `CastRemotingConnector` 调用补齐 `BUILDFLAG(ENABLE_MEDIA_REMOTING)` 守卫 |
| `enable_oop_printing = false` | `printing/printing_context_mac.mm` | 为 `GetAbsoluteSystemDestinationLocation` 补齐 `BUILDFLAG(ENABLE_OOP_PRINTING_NO_OOP_BASIC_PRINT_DIALOG)` 守卫 |
| `enable_library_cdms = false` | `chrome/renderer/chrome_content_renderer_client.cc` | 修复 `std::move(cb).Run({}, {})` 双参数回调签名 |
| `enable_chrome_notifications = false` | `chrome/browser/notifications/notification_platform_bridge_delegator.cc` | 无系统通知桥且无 Chrome MessageCenter 回退时优雅降级返回，避免 `CHECK(bridge)` 空指针崩溃 |
| Xcode 16.4 (`MacOSX15.5.sdk`) 缺少 macOS 26/26.2 新符号 | `base/process/launch_mac.cc`、`base/process/process_metrics_apple.mm`、`skia/ext/skia_utils_mac.mm`、`ui/display/mac/screen_utils_mac.mm`、`chrome/browser/ui/views/frame/browser_native_widget_mac.mm`、`components/remote_cocoa/app_shim/native_widget_ns_window_bridge.mm`、`ui/accelerated_widget_mac/ca_renderer_layer_tree.mm`、`device/fido/mac/icloud_keychain_sys.mm`、`ui/accessibility/platform/{ax_private_attributes_mac.h,ax_private_webkit_constants_mac.h}` | 使用 `#if defined(__MAC_26_0)` / `#if defined(__MAC_26_2)` / `#if defined(HOST_VM_INFO64_REV2_COUNT)` 守卫 macOS 26 新 API 与 137 个辅助功能常量定义 |

---

## 4. M160 静态核实出的桌面端约束

对照 M160.0.8191.0 的 `BUILD.gn` 断言与 macOS 源码，以下 GN 开关在 macOS 桌面端存在无条件 `assert`、硬编译依赖或 `#error`，不能直接设为 `false`，均已改用第 3 节的运行时 + UI/WebUI + 资源 `.pak` 裁剪方案：

1. `enable_supervised_users`：`chrome/browser/BUILD.gn`、`chrome/common/BUILD.gn` 顶层无条件 `assert(enable_supervised_users)`。
2. `build_with_model_execution`：`chrome/browser/BUILD.gn` 无条件依赖 `//chrome/browser/ai`（内含 `assert(build_with_model_execution)`）。
3. `enable_lens_desktop` / `enable_lens_overlay_backend`：`chrome/browser/BUILD.gn` 与 `chrome/browser/ui/BUILD.gn` 无条件依赖 `//chrome/browser/ui/lens`。
4. `enable_extensions` / `enable_guest_view`：桌面版 `//chrome/browser` 与扩展子系统深度耦合，且 `extensions/BUILD.gn` 断言 `!enable_extensions || enable_guest_view`。
5. `use_cups`：`printing/printing_context_mac.mm` 在 macOS 下无条件 `#error "CUPS must be enabled."`。
6. `enable_printing` / `enable_print_preview` / `enable_pdf` / `enable_plugins` / `enable_compose` / `enable_screen_ai_service` / `enable_on_device_translation` / `enable_speech_service` / `enable_background_mode` / `enable_background_contents` / `safe_browsing_mode = 0` / `enable_captive_portal_detection` / `enterprise_data_controls` / `enterprise_cache_encryption` / `enterprise_watermark` / `enterprise_cloud_content_analysis`：均在桌面端目标图中存在无条件依赖或断言，已通过 `BUILDFLAG(IS_LITE_CLIENT)` 在运行时/UI/WebUI/资源层彻底关闭。
7. `rtc_enable_sctp = false`：Blink `peerconnection` 缺少 `#ifdef RTC_ENABLE_SCTP` 守卫，因此保持默认开启，WebRTC 改由 OpenH264/gRPC/benchmarks/dav1d + Web API/WebUI/pak 层面裁除。

---

## 5. 构建与打包指南

### 5.1 单架构编译与验证 (`arm64`)

```bash
# 1. 验证 arm64 + x64 GN 生成
./tools/lite_client/build_mac_universal.sh --gn-only

# 2. 编译单架构 arm64（24 GB 内存设备推荐默认 JOBS=6，避免高并发 Clang 内存峰值）
./tools/lite_client/build_mac_universal.sh --arm64-only
```

产出路径：`out/LiteArm64/Chromium.app`

### 5.2 正式构建 macOS Universal (`arm64` + `x64`)

```bash
./tools/lite_client/build_mac_universal.sh
```

产出路径：`out/LiteUniversal/Chromium.app`（脚本自动依次编译 `arm64` 与 `x64`，并调用 `chrome/installer/mac/universalizer.py` 合并双架构、用 `lipo -info` 校验）。

> 在 Apple M4（10 核 / 24 GB 内存）上，使用 `-j 6` 执行单架构 Official+ThinLTO Release 全量构建耗时约 2～3 小时；二次增量重链因 ThinLTO 缓存生效仅需 ~1 分钟。双架构 Universal 建议夜间执行。

### 5.3 替换自定义程序图标

准备任意 1024×1024 全出血主图，执行一键脚本即可更新全部 5 层图标（含重新编译 `Assets.car` 与 `app.icns`），随后增量编译并刷新 macOS 图标缓存：

```bash
swift tools/lite_client/update_icons.swift path/to/your_icon_1024.png
autoninja -C out/LiteArm64 -j 6 chrome
touch out/LiteArm64/Chromium.app
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f out/LiteArm64/Chromium.app
```

---

## 6. 实机验证记录（2026-12-25）

### 6.1 编译、打包与体积实测

- [x] `gclient sync -D --no-history`：完成 M160 全部源码与 115 个 hooks 同步
- [x] `./tools/lite_client/build_mac_universal.sh --gn-only`：`out/LiteArm64` 与 `out/LiteX64`（46,381 targets）均 0 错误通过
- [x] `autoninja -C out/LiteArm64 -j 6 chrome`：**全量 76,000+ 步 Official Release + ThinLTO + `-Werror` 编译与链接全部成功**
- [x] **实测 `out/LiteArm64/Chromium.app` 体积明细**（总计 **312 MB**）：
  - `Chromium Framework` 主二进制：**269 MB**
  - `Libraries/`（EGL/GLESv2/SwiftShader 等）：**16 MB**
  - `Resources/` 总计：**24 MB**
    - `icudtl.dat`：**10 MB**
    - `resources.pak`：**9.7 MB**（对比标准 `out/Default` 的 **35 MB** 缩减 **72.3%**，省 25.3 MB）
    - `gpu_shader_cache.bin`：**946 KB**
    - `chrome_200_percent.pak`：**758 KB**；`chrome_100_percent.pak`：**412 KB**
    - `v8_context_snapshot.arm64.bin`：**745 KB**
    - 语言包：仅保留 `en.lproj`（**580 KB**）+ `zh_CN.lproj`（**588 KB**）= **1.16 MB**（对比标准 228 个 `.lproj` 共 **50 MB** 缩减 **97.7%**，省 ~49 MB）
  - `Helpers/`：**2.6 MB**

### 6.2 运行时实测结果

- [x] **版本校验**：`out/LiteArm64/Chromium.app/Contents/MacOS/Chromium --version` → `Chromium 160.0.8191.0`
- [x] **启动、页面渲染与优雅退出**：无头模式加载页面成功（V8 `16.0.138`，CDP `/json/version` 与 `/json/list` 正常返回），`SIGTERM` 后 0 秒级优雅退出（`exit 0`），无崩溃、无扩展/通知报错
- [x] **Web API 裁剪实测生效**：页面 JS 实测结果：
  - 已裁 API 均为 `undefined`：`navigator.usb`、`navigator.bluetooth`、`navigator.hid`、`navigator.serial`、`navigator.xr`、`window.PaymentRequest`、`navigator.mediaDevices.getDisplayMedia`、`window.EyeDropper`
  - 核心 Web API 正常可用：`fetch`（`function`）、`HTMLCanvasElement`（`function`）
- [x] **彻底更名 Aether 与实机验收**：
  - 产出 `out/LiteArm64/Aether.app`（**318 MB**，版本 `Aether 160.0.8191.0`），`CFBundleIdentifier = com.im0xcc.aether`、`CrProductDirName = Aether`、`en.lproj` 与 `zh_CN.lproj` 的 `InfoPlist.strings` 全部正确中文化
  - 主进程与子进程均为 `Aether` / `Aether Helper` / `Aether Framework`，`smoke_test.sh` 全项通过

### 6.3 待手动桌面 GUI 验收项
- [ ] 双击/命令行打开 `out/LiteArm64/Chromium.app`，确认多标签浏览、地址栏、下载、历史、书签、设置页面与中文界面正常
- [ ] 确认打印（`Cmd + P` / 菜单）、DevTools（`Cmd + Option + I`）、扩展、密码管理、翻译、Glic/Lens/Cast 入口均已隐藏或不可用
- [ ] 需要双架构发布包时执行 `./tools/lite_client/build_mac_universal.sh` 生成 `out/LiteUniversal/Chromium.app`
