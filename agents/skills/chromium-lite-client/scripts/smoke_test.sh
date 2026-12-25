#!/usr/bin/env bash
# Smoke-test a built Chromium Lite Client .app bundle on macOS.
# Usage:
#   ./agents/skills/chromium-lite-client/scripts/smoke_test.sh [path/to/Chromium.app]

set -euo pipefail

APP_NAME="$(awk -F= '/^PRODUCT_FULLNAME=/{print $2}' chrome/app/theme/chromium/BRANDING | tr -d '\r')"
APP_NAME="${APP_NAME:-Chromium}"
APP_PATH="${1:-out/LiteArm64/${APP_NAME}.app}"
BIN="${APP_PATH}/Contents/MacOS/${APP_NAME}"
RES_DIR="${APP_PATH}/Contents/Frameworks/${APP_NAME} Framework.framework/Versions/Current/Resources"
PORT=19229
PROFILE_DIR="$(mktemp -d /tmp/lite-client-smoke.XXXXXX)"
LOG_FILE="${PROFILE_DIR}/browser.log"

cleanup() {
  if [[ -n "${BROWSER_PID:-}" ]] && kill -0 "${BROWSER_PID}" 2>/dev/null; then
    kill -9 "${BROWSER_PID}" 2>/dev/null || true
    wait "${BROWSER_PID}" 2>/dev/null || true
  fi
  rm -rf "${PROFILE_DIR}"
}
trap cleanup EXIT

if [[ ! -x "${BIN}" ]]; then
  echo "ERROR: Binary not found or not executable: ${BIN}" >&2
  exit 1
fi

echo "==> 1. Version & Bundle Size"
"${BIN}" --version
du -sh "${APP_PATH}"
ls -lh "${RES_DIR}/resources.pak"
echo "Locales:"
du -sh "${RES_DIR}"/*.lproj

echo "==> 2. Headless Launch, JS Runtime & Trimmed Web API Check"
TEST_URL='data:text/html,<script>document.title=JSON.stringify({usb:typeof navigator.usb,bt:typeof navigator.bluetooth,hid:typeof navigator.hid,serial:typeof navigator.serial,xr:typeof navigator.xr,pay:typeof window.PaymentRequest,gdm:typeof(navigator.mediaDevices&&navigator.mediaDevices.getDisplayMedia),eye:typeof window.EyeDropper,fetch:typeof fetch,canvas:typeof HTMLCanvasElement})</script>'

"${BIN}" --headless --disable-gpu --no-first-run --no-default-browser-check \
  --user-data-dir="${PROFILE_DIR}" \
  --remote-debugging-port="${PORT}" \
  "${TEST_URL}" >"${LOG_FILE}" 2>&1 &
BROWSER_PID=$!

for _ in $(seq 1 15); do
  if curl -sf "http://127.0.0.1:${PORT}/json/version" >/dev/null 2>&1; then
    break
  fi
  sleep 0.5
done

echo "CDP /json/version:"
curl -sf "http://127.0.0.1:${PORT}/json/version"
echo ""

sleep 1
LIST_JSON="$(curl -sf "http://127.0.0.1:${PORT}/json/list")"
echo "Page API probe:"
echo "${LIST_JSON}" | grep '"title"'

for api in usb bt hid serial xr pay gdm eye; do
  if ! echo "${LIST_JSON}" | grep -q "&quot;${api}&quot;:&quot;undefined&quot;"; then
    echo "FAIL: Expected trimmed Web API '${api}' to be undefined!" >&2
    exit 1
  fi
done

for api in fetch canvas; do
  if ! echo "${LIST_JSON}" | grep -q "&quot;${api}&quot;:&quot;function&quot;"; then
    echo "FAIL: Expected core Web API '${api}' to be function!" >&2
    exit 1
  fi
done

echo "==> 3. Clean SIGTERM Shutdown Check"
kill -TERM "${BROWSER_PID}"
for _ in $(seq 1 10); do
  if ! kill -0 "${BROWSER_PID}" 2>/dev/null; then
    break
  fi
  sleep 0.5
done

if kill -0 "${BROWSER_PID}" 2>/dev/null; then
  echo "FAIL: Browser did not exit cleanly within 5s after SIGTERM" >&2
  exit 1
fi

set +e
wait "${BROWSER_PID}"
EXIT_CODE=$?
set -e
BROWSER_PID=""

echo "Exit code: ${EXIT_CODE}"
if [[ "${EXIT_CODE}" -ne 0 ]]; then
  echo "FAIL: Non-zero exit code ${EXIT_CODE}" >&2
  cat "${LOG_FILE}" >&2
  exit 1
fi

echo "==> PASS: Chromium Lite Client smoke test succeeded!"
