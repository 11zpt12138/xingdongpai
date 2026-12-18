#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

: "${APPLE_ID:?请设置环境变量 APPLE_ID，例如 export APPLE_ID=you@example.com}"
: "${APPLE_APP_PASSWORD:?请设置 APPLE_APP_PASSWORD（Apple ID 专用密码，不是登录密码）}"

IPA="$(find "$ROOT/build/export" -maxdepth 1 -name '*.ipa' -print -quit)"
[ -n "$IPA" ] || { echo "找不到 IPA，请先运行 scripts/build.sh"; exit 1; }

echo "上传：$IPA"
xcrun altool --upload-app \
  --type ios \
  --file "$IPA" \
  --username "$APPLE_ID" \
  --password "$APPLE_APP_PASSWORD"

echo "上传完成。请到 App Store Connect 的 TestFlight / 活动页查看构建处理结果。"
