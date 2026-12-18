#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

if grep -q "YOUR_TEAM_ID" scripts/ExportOptions.plist; then
  echo "请先编辑 scripts/ExportOptions.plist，把 YOUR_TEAM_ID 换成你的 Apple Team ID。"
  exit 1
fi

echo "==> 生成工程"
xcodegen generate

mkdir -p build
echo "==> 归档 iOS App（包含 watchOS App）"
xcodebuild -scheme XingDongPai \
  -configuration Release \
  -destination 'generic/platform=iOS' \
  -archivePath "$ROOT/build/XingDongPai.xcarchive" \
  clean archive

echo "==> 导出 IPA"
xcodebuild -exportArchive \
  -archivePath "$ROOT/build/XingDongPai.xcarchive" \
  -exportOptionsPlist "$ROOT/scripts/ExportOptions.plist" \
  -exportPath "$ROOT/build/export"

echo "完成：IPA 在 build/export/"
