# Chromium Lite Client — File Map & Constraints Reference

## 1. Infrastructure & Build Files

| Purpose | File(s) |
|---|---|
| Global GN args (`is_lite_client`, `lite_client_locales`) | `build/config/lite_client.gni` |
| C++ buildflag target (`//build:lite_client_buildflags`) | `build/BUILD.gn` |
| Locale packaging filter (`shipped_pak_locales`) | `build/config/locales.gni` |
| Shared / per-arch GN args | `tools/lite_client/{args_common.gn,args_mac_arm64.gn,args_mac_x64.gn}` |
| macOS build & universalizer script | `tools/lite_client/build_mac_universal.sh` |
| Pak & bundle trimming | `chrome/chrome_paks.gni`, `chrome/browser/resources/BUILD.gn`, `chrome/BUILD.gn` |
| Master documentation | `docs/lite_client_trimming.md` |
| Icon generator & master artwork | `tools/lite_client/update_icons.swift`, `tools/lite_client/icon_source/` |
| Brand name, Bundle ID & string rebranding | `chrome/app/theme/chromium/BRANDING`, `chrome/app/app-Info.plist` (`CrProductDirName`), `tools/lite_client/rebrand_strings.py`, `chrome/app/chromium_strings.grd`, `chrome/app/resources/chromium_strings_zh-CN.xtb`, `components/components_chromium_strings.grd`, `components/strings/components_chromium_strings_zh-CN.xtb` |
| macOS app icons (5 layers) | `chrome/app/theme/chromium/mac/{app.icns,Assets.car,Assets.xcassets/*}`, `chrome/app/theme/chromium/product_logo*`, `chrome/app/theme/default_{100,200}_percent/chromium/*`, `components/resources/default_{100,200}_percent/chromium/*`, `components/vector_icons/chromium/{product,product_refresh}.icon`, `chrome/app/vector_icons/chrome_product.icon` |

## 2. Trimmed Modules -> Exact Source Locations

| Capability | Primary Source File(s) |
|---|---|
| Printing | `chrome/browser/profiles/profile_impl.cc`, `chrome/browser/ui/browser_command_controller.cc`, `chrome/browser/ui/toolbar/app_menu_model.cc`, `chrome/browser/ui/cocoa/main_menu_builder.mm`, `chrome/browser/ui/webui/chrome_web_ui_configs.cc`, `chrome/chrome_paks.gni` |
| WebRTC & AV1 | `tools/lite_client/args_common.gn` (`rtc_use_h264`, `media_use_openh264`, `rtc_enable_grpc`, `rtc_enable_google_benchmarks`, `rtc_use_catapult_histograms`, `enable_dav1d_decoder`), `chrome/browser/ui/browser_ui_prefs.cc`, `chrome/browser/ui/webui/chrome_web_ui_configs.cc`, `chrome/browser/resources/BUILD.gn`, `content/child/runtime_features.cc` |
| DevTools | `chrome/browser/devtools/devtools_window.cc`, `chrome/browser/resources/BUILD.gn`, `chrome/BUILD.gn`, UI menu/command files |
| Extensions | `chrome/browser/extensions/chrome_extension_system.cc`, UI menu/command/WebUI/pak files |
| PDF external open | `chrome/browser/plugins/plugin_prefs_factory.cc` (`kPluginsAlwaysOpenPdfExternally = true`) |
| Safe Browsing | `components/safe_browsing/core/common/safe_browsing_prefs.cc` |
| Compose | `components/compose/core/browser/compose_features.cc` |
| Password Manager | `components/password_manager/core/browser/password_manager.cc` |
| Autofill & Autofill AI | `components/autofill/core/common/autofill_prefs.cc` |
| Google Sign-in & Sync | `components/signin/internal/identity_manager/primary_account_manager.cc`, `components/sync/base/command_line_switches.cc` |
| Translate | `chrome/browser/ui/browser_ui_prefs.cc` |
| Glic (Gemini) | `chrome/browser/glic/public/glic_enabling.cc` |
| Google Lens | `components/lens/lens_features.cc` |
| Cast / Media Router | `chrome/browser/media/router/media_router_feature.cc`, `chrome/browser/media/router/mojo/media_router_desktop.cc` |
| Optimization Guide / AI | `components/optimization_guide/core/optimization_guide_features.cc` |
| Segmentation Platform | `components/segmentation_platform/public/features.cc` |
| Commerce / Shopping | `components/commerce/core/commerce_feature_list.cc` |
| History Clusters | `components/history_clusters/core/features.cc` |
| Read Anything | `ui/accessibility/accessibility_features.cc` |
| Metrics (UMA/UKM) | `chrome/browser/metrics/chrome_metrics_services_manager_client.cc` |
| Variations (Finch) | `components/variations/service/variations_service.cc` |
| Network Time | `components/network_time/network_time_tracker.cc` |
| Domain Reliability | `chrome/browser/domain_reliability/service_factory.cc` |
| Component Updater | `chrome/browser/component_updater/registration.cc` (keeps only `SSLErrorAssistant`, `CRLSet`, `PKIMetadata`) |
| Trusted / Untrusted WebUIs | `chrome/browser/ui/webui/chrome_web_ui_configs.cc`, `chrome/browser/ui/webui/chrome_untrusted_web_ui_configs.cc` |
| Blink Web APIs (22 disabled) | `content/child/runtime_features.cc` |

## 3. M160 macOS Desktop GN Flag Constraints (DO NOT SET TO `false`)

These flags have unconditional `assert(...)`, hard target dependencies, or
platform `#error` directives on macOS desktop M160. Trim them via
`BUILDFLAG(IS_LITE_CLIENT)` instead:

- `enable_supervised_users` (`chrome/browser/BUILD.gn`, `chrome/common/BUILD.gn`)
- `build_with_model_execution` (`//chrome/browser/ai` unconditional dep)
- `enable_lens_desktop`, `enable_lens_overlay_backend` (`//chrome/browser/ui/lens`)
- `enable_extensions`, `enable_guest_view` (`extensions/BUILD.gn` assert)
- `use_cups` (`printing/printing_context_mac.mm` `#error "CUPS must be enabled."`)
- `enable_printing`, `enable_print_preview`
- `enable_pdf`, `enable_plugins`
- `enable_compose`, `enable_screen_ai_service`, `enable_on_device_translation`, `enable_speech_service`
- `enable_background_mode`, `enable_background_contents`
- `safe_browsing_mode = 0`, `enable_captive_portal_detection`
- `enterprise_data_controls`, `enterprise_cache_encryption`, `enterprise_watermark`, `enterprise_cloud_content_analysis`
- `rtc_enable_sctp = false` (Blink `peerconnection` lacks `#ifdef RTC_ENABLE_SCTP` guards)

## 4. Upstream Missing-Guard & Xcode 16.4 SDK Compat Files

- `enterprise_proxy = false`:
  - `chrome/browser/enterprise/net/{enterprise_network_auth_service_factory.cc,enterprise_proxy_error_service_factory.cc,enterprise_proxy_service_factory.cc,proxy_error_utils.cc}`
  - `chrome/browser/net/proxy_service_factory.cc`
  - `chrome/browser/ui/login/http_auth_coordinator.cc`
  - `components/enterprise/net/content/enterprise_proxy_tab_helper.{h,cc}`
  - `components/proxy_config/{pref_proxy_config_tracker_impl.cc,proxy_override_rules_policy_handler.cc,proxy_prefs_utils.cc}`
- `enable_bound_session_credentials = false`:
  - `chrome/browser/{about_flags.cc,global_features.cc}`
  - `chrome/browser/metrics/chrome_browser_main_extra_parts_metrics.cc`
  - `chrome/browser/net/profile_network_context_service.cc`
  - `chrome/browser/ui/webui/unexportable_keys_internals/unexportable_keys_internals_ui.cc`
- `enable_media_remoting = false`: `chrome/browser/media/router/mojo/media_router_desktop.cc`
- `enable_oop_printing = false`: `printing/printing_context_mac.mm`
- `enable_library_cdms = false`: `chrome/renderer/chrome_content_renderer_client.cc`
- `enable_chrome_notifications = false`: `chrome/browser/notifications/notification_platform_bridge_delegator.cc`
- Xcode 16.4 (`MacOSX15.5.sdk`) missing macOS 26/26.2 symbols:
  - `base/process/{launch_mac.cc,process_metrics_apple.mm}`
  - `skia/ext/skia_utils_mac.mm`
  - `ui/display/mac/screen_utils_mac.mm`
  - `chrome/browser/ui/views/frame/browser_native_widget_mac.mm`
  - `components/remote_cocoa/app_shim/native_widget_ns_window_bridge.mm`
  - `ui/accelerated_widget_mac/ca_renderer_layer_tree.mm`
  - `device/fido/mac/icloud_keychain_sys.mm`
  - `ui/accessibility/platform/{ax_private_attributes_mac.h,ax_private_webkit_constants_mac.h}`
