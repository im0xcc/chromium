---
name: chromium-lite-client
description: >-
  Guides modifying, trimming, restoring, debugging, building, and verifying the
  Chromium Lite Client (macOS arm64/x64/Universal) on the `lite-client` branch.
  Use when asked to disable or re-enable Chromium features, WebUIs, .pak
  resources, locales, or Blink Web APIs; adjust GN flags; fix compile/link/SDK
  or runtime errors caused by trimming; or build and smoke-test `Chromium.app`.
---

# Chromium Lite Client Modification Runbook

This workspace maintains a deeply trimmed desktop Chromium client controlled by
a single GN flag (`is_lite_client`) and C++ macro (`BUILDFLAG(IS_LITE_CLIENT)`).

## Core Architecture

- **Global switch**: `build/config/lite_client.gni` declares `is_lite_client`
  and `lite_client_locales` (default `["en-US", "zh-CN"]`).
- **C++ buildflag header**: `//build:lite_client_buildflags` in `build/BUILD.gn`
  generates `#include "build/lite_client_buildflags.h"`. Any target using
  `BUILDFLAG(IS_LITE_CLIENT)` MUST add `"//build:lite_client_buildflags"` to its
  `deps` in `BUILD.gn`.
- **GN args**: `tools/lite_client/args_common.gn` (shared L0/L1 flags),
  imported by `args_mac_arm64.gn` and `args_mac_x64.gn`.
- **Build script**: `tools/lite_client/build_mac_universal.sh` (supports
  `--gn-only`, `--arm64-only`, and full Universal merge via
  `chrome/installer/mac/universalizer.py`).
- **Full file & constraint map**: Read
  [trimming_map.md](./references/trimming_map.md) before editing any module so
  you do not touch desktop-coupled GN flags or miss coupled files.

---

## Workflow 1: Trim / Disable an Additional Feature

Follow this layered order from cheapest/safest to deepest:

1. **Check GN flag safety first**:
   - Inspect `declare_args()` and `git grep "assert(.*<flag>"` before adding a
     flag to `tools/lite_client/args_common.gn`.
   - Never disable flags listed as desktop-coupled in
     [trimming_map.md](./references/trimming_map.md) (they fail `gn gen` or
     macOS `#error` checks).
2. **Strip resources / `.pak` bundles**:
   - Dev/internal WebUI `.pak` -> guard inside `if (!is_lite_client)` in
     `chrome/browser/resources/BUILD.gn` (`dev_ui_paks`).
   - Feature WebUI / asset `.pak` -> guard in `chrome/chrome_paks.gni`
     (`chrome_extra_paks` / `chrome_repack_percent`).
   - Preloaded bundle data -> guard in `chrome/BUILD.gn`.
3. **Disable C++ runtime / feature / pref defaults**:
   - Guard with `#if BUILDFLAG(IS_LITE_CLIENT)` (and add
     `"//build:lite_client_buildflags"` to that target's `deps`).
   - Prefer disabling at default pref registration, `BASE_FEATURE` default
     state, or service/factory `ShouldCreateService()` / `IsEnabled()` gates.
   - Watch for `-Werror` (`-Wunused-function`, `-Wunreachable-code`,
     `-Wunused-private-field`) when short-circuiting functions.
4. **Hide UI, commands & WebUI**:
   - Commands/shortcuts: `chrome/browser/ui/browser_command_controller.cc`
   - Three-dot menu: `chrome/browser/ui/toolbar/app_menu_model.cc`
   - macOS menu bar: `chrome/browser/ui/cocoa/main_menu_builder.mm`
   - `chrome://` pages: `chrome/browser/ui/webui/chrome_web_ui_configs.cc`
   - `chrome-untrusted://` pages:
     `chrome/browser/ui/webui/chrome_untrusted_web_ui_configs.cc`
5. **Disable Blink Web APIs (if web-exposed)**:
   - Add `WebRuntimeFeatures::Enable<Feature>(false);` inside the
     `#if BUILDFLAG(IS_LITE_CLIENT)` block in
     `content/child/runtime_features.cc`.

---

## Workflow 2: Restore / Re-enable a Trimmed Feature

A trimmed feature typically spans up to 6 layers. Look up the module in
[trimming_map.md](./references/trimming_map.md) and undo **all** of its layers:

1. `tools/lite_client/args_common.gn` (GN build flags, if any).
2. `chrome/chrome_paks.gni` / `chrome/browser/resources/BUILD.gn` (restore its
   `.pak` so WebUI/assets do not 404 or log manifest parse errors).
3. Feature/pref/service C++ source file (remove or invert
   `BUILDFLAG(IS_LITE_CLIENT)` override).
4. `chrome/browser/ui/webui/chrome_web_ui_configs.cc` (or
   `chrome_untrusted_web_ui_configs.cc`).
5. UI entry points (`browser_command_controller.cc`, `app_menu_model.cc`,
   `main_menu_builder.mm`).
6. `content/child/runtime_features.cc` (if Blink APIs were disabled).

---

## Workflow 3: Change Shipped Locales

- Edit `lite_client_locales` in `build/config/lite_client.gni` (or override in
  `tools/lite_client/args_common.gn`).
- **NEVER modify `platform_pak_locales` in `build/config/locales.gni`**: GRIT
  enforces `--assert-output-file-list` against `.grd` files. Only
  `shipped_pak_locales` and `shipped_locales_as_apple_outputs` control what is
  packaged into `Chromium.app`.

---

## Workflow 4: Fix Upstream Guard, SDK & Runtime Issues

- **Missing upstream `BUILDFLAG(...)` guards**: When a disabled GN flag triggers
  compile or `SOLINK` undefined-symbol errors, guard the caller sites cleanly
  with `#if BUILDFLAG(...)` rather than reverting the GN flag (unless the flag
  is deeply coupled across dozens of targets). See examples in
  [trimming_map.md](./references/trimming_map.md).
- **Xcode 16.4 (`MacOSX15.5.sdk`) vs M160 macOS 26 APIs**:
  - Keep `use_clang_modules = false` and `use_unified_system_module = false` in
    `args_common.gn`.
  - Guard macOS 26/26.2 symbols with `#if defined(__MAC_26_0)` /
    `#if defined(__MAC_26_2)` or `#if defined(HOST_VM_INFO64_REV2_COUNT)`.
- **Runtime invariants**:
  - Never leave a component loader trying to load manifests stripped from
    `resources.pak`.
  - When `enable_chrome_notifications = false`, notification bridges may both be
    null in headless or restricted environments; keep null-safe fallbacks in
    `NotificationPlatformBridgeDelegator`.

---

## Workflow 5: Replace App Icons Thoroughly (All 5 Layers)

On macOS M160, replacing only `app.icns` does NOT update the Dock/Finder icon
because `app-Info.plist` sets `CFBundleIconName = AppIcon` (read from
`Assets.car`). Always replace all 5 layers:

1. Run the zero-dependency Swift generator on any 1024×1024 full-bleed PNG/JPG:
   ```bash
   swift tools/lite_client/update_icons.swift path/to/master_1024.png
   ```
   This updates `app.icns`, `Assets.xcassets`, compiled `Assets.car` (via
   `xcrun actool`), `chrome/app/theme/{chromium,default_{100,200}_percent/chromium}/*`,
   and `components/resources/default_{100,200}_percent/chromium/*` (both
   `Chromium.app` and `Chromium Helper (Alerts).app` pick up `app.icns` +
   `Assets.car` automatically).
2. If the silhouette changed, also update the SVG & Skia vector icons listed in
   [trimming_map.md](./references/trimming_map.md):
   `chrome/app/theme/chromium/product_logo{,_animation}.svg`,
   `components/vector_icons/chromium/{product,product_refresh}.icon`, and
   `chrome/app/vector_icons/chrome_product.icon`.
3. Rebuild incrementally (`autoninja -C out/LiteArm64 -j 6 chrome`) and refresh
   macOS LaunchServices icon cache:
   ```bash
   touch out/LiteArm64/Chromium.app
   /System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f out/LiteArm64/Chromium.app
   ```

---

## Workflow 6: Rebrand App Name & Bundle ID

Current brand: **Aether** (`com.im0xcc.aether`, `Aether.app`,
`~/Library/Application Support/Aether`). To rename again cleanly without
breaking Chinese `zh-CN` GRIT translations:

1. Update `chrome/app/theme/chromium/BRANDING` (`PRODUCT_FULLNAME`,
   `PRODUCT_SHORTNAME`, `MAC_BUNDLE_ID`, `COMPANY_*`, `COPYRIGHT`).
   `chrome/app/app-Info.plist` already uses `CrProductDirName = ${CHROMIUM_SHORT_NAME}`.
2. Run the GRIT-fingerprint-preserving rebrand script (remaps `<translation id>`
   fingerprints in `*_zh-CN.xtb` so localized strings never fall back to English):
   ```bash
   python3 tools/lite_client/rebrand_strings.py <OldBrand> <NewBrand>
   ```
3. Regenerate horizontal wordmark PNGs (reads `PRODUCT_SHORTNAME` from `BRANDING`):
   ```bash
   swift tools/lite_client/update_icons.swift
   ```
4. Re-run `./tools/lite_client/build_mac_universal.sh --gn-only`, rebuild
   `autoninja -C out/LiteArm64 -j 6 chrome`, and run `smoke_test.sh` (both
   scripts auto-read `PRODUCT_FULLNAME` from `BRANDING`).

---

## Workflow 7: Build, Verify & Document

1. **Validate GN on both architectures** (whenever `.gn`/`.gni` files change):
   ```bash
   ./tools/lite_client/build_mac_universal.sh --gn-only
   gn check out/LiteArm64
   ```
2. **Build `arm64` with memory-safe concurrency**:
   - On 24 GB Apple Silicon Macs, always cap concurrency at `-j 6` (`JOBS=6`)
     to avoid Clang OOM (`exit=134`):
     ```bash
     autoninja -C out/LiteArm64 -j 6 chrome
     ```
   - ThinLTO cache (`out/LiteArm64/thinlto-cache`) makes incremental C++ edits
     relink in ~1–2 minutes.
3. **Run the automated smoke test**:
   ```bash
   ./agents/skills/chromium-lite-client/scripts/smoke_test.sh
   ```
   Verify: `--version` prints cleanly, `Chromium.app` size is reported, headless
   page load returns `/json/version` and `/json/list`, trimmed Web APIs report
   `undefined`, core Web APIs (`fetch`, `HTMLCanvasElement`) report `function`,
   and `SIGTERM` exits with code `0`.
4. **Optional GUI preview** (isolated profile):
   ```bash
   open -n out/LiteArm64/Chromium.app --args --no-first-run \
     --no-default-browser-check --user-data-dir=/tmp/chromium-lite-preview
   ```
5. **Update documentation & commit cleanly**:
   - Sync changes and measured sizes into `docs/lite_client_trimming.md`.
   - Explicitly `git add` only modified tracked files (never `git add -A`, to
     avoid staging submodule pointer noise).
   - Do not `git push` unless explicitly requested by the user.
