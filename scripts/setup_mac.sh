#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

echo "==> 检查 Xcode"
xcode-select -p >/dev/null || { echo "请先安装 Xcode 并执行 sudo xcode-select -s /Applications/Xcode.app"; exit 1; }

echo "==> 安装 XcodeGen（已安装则跳过）"
if ! command -v xcodegen >/dev/null 2>&1; then
  brew install xcodegen
fi

echo "==> 生成 Xcode 工程"
xcodegen generate

echo "==> 打开工程"
open XingDongPai.xcodeproj
echo "完成。在 Xcode 中选择 Team、连接真机后运行。"
