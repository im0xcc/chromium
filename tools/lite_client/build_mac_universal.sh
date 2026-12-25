#!/usr/bin/env bash
# Build Chromium Lite Client for macOS (arm64, x64, or universal).
# Usage:
#   ./tools/lite_client/build_mac_universal.sh               # Build arm64 + x64 and merge universal .app
#   ./tools/lite_client/build_mac_universal.sh --arm64-only  # Build arm64 only (faster verification)
#   ./tools/lite_client/build_mac_universal.sh --gn-only     # Run gn gen only for arm64 + x64

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SRC_DIR="$(cd "${SCRIPT_DIR}/../.." && pwd)"
cd "${SRC_DIR}"

OUT_ARM64="out/LiteArm64"
OUT_X64="out/LiteX64"
OUT_UNIV="out/LiteUniversal"
MODE="universal"
JOBS="${JOBS:-6}"
APP_NAME="$(awk -F= '/^PRODUCT_FULLNAME=/{print $2}' chrome/app/theme/chromium/BRANDING | tr -d '\r')"
APP_NAME="${APP_NAME:-Chromium}"

for arg in "$@"; do
  case "${arg}" in
    --arm64-only) MODE="arm64" ;;
    --gn-only)    MODE="gn-only" ;;
    -h|--help)
      sed -n '2,6p' "$0"
      exit 0
      ;;
    *)
      echo "Unknown option: ${arg}" >&2
      exit 1
      ;;
  esac
done

prepare_out_dir() {
  local out_dir="$1"
  local args_file="$2"
  mkdir -p "${out_dir}"
  cp "${args_file}" "${out_dir}/args.gn"
  echo "==> gn gen ${out_dir}"
  gn gen "${out_dir}"
}

prepare_out_dir "${OUT_ARM64}" "tools/lite_client/args_mac_arm64.gn"

if [[ "${MODE}" != "arm64" ]]; then
  prepare_out_dir "${OUT_X64}" "tools/lite_client/args_mac_x64.gn"
fi

if [[ "${MODE}" == "gn-only" ]]; then
  echo "==> GN generation complete."
  exit 0
fi

echo "==> Building chrome (arm64) in ${OUT_ARM64} (-j ${JOBS})"
autoninja -C "${OUT_ARM64}" -j "${JOBS}" chrome

if [[ "${MODE}" == "arm64" ]]; then
  echo "==> arm64 build complete: ${OUT_ARM64}/${APP_NAME}.app"
  du -sh "${OUT_ARM64}/${APP_NAME}.app"
  exit 0
fi

echo "==> Building chrome (x64) in ${OUT_X64} (-j ${JOBS})"
autoninja -C "${OUT_X64}" -j "${JOBS}" chrome

echo "==> Merging arm64 + x64 into macOS Universal bundle: ${OUT_UNIV}/${APP_NAME}.app"
rm -rf "${OUT_UNIV}/${APP_NAME}.app"
mkdir -p "${OUT_UNIV}"
python3 chrome/installer/mac/universalizer.py \
  "${OUT_ARM64}/${APP_NAME}.app" \
  "${OUT_X64}/${APP_NAME}.app" \
  "${OUT_UNIV}/${APP_NAME}.app"

echo "==> Verifying universal Mach-O binary:"
lipo -info "${OUT_UNIV}/${APP_NAME}.app/Contents/MacOS/${APP_NAME}"
du -sh "${OUT_UNIV}/${APP_NAME}.app"
