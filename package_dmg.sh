#!/bin/bash
# Package the built CamRecovery15 .app into a compressed macOS DMG.
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
BASE="${CAMRECOVERY_WORKSPACE:-$(cd "$SCRIPT_DIR/.." && pwd)}"
APP="${CAMRECOVERY_APP:-$BASE/CamRecovery15-v0.5.4-macOS-arm64.app}"
DMG="${CAMRECOVERY_DMG:-$BASE/CamRecovery15-v0.5.4-macOS-arm64.dmg}"
ROOT="${CAMRECOVERY_DMG_ROOT:-$BASE/.local/dmg-root-v054}"

echo "[1/3] 重建并签名 App"
"$SCRIPT_DIR/build_mac_app.sh" >/dev/null

echo "[2/3] 准备 DMG 内容"
mkdir -p "$ROOT"
ln -sfn /Applications "$ROOT/Applications"
ditto "$APP" "$ROOT/CamRecovery15.app"

echo "[3/3] 生成压缩 DMG"
hdiutil create -volname "CamRecovery15 v0.5.4" -srcfolder "$ROOT" -ov -format UDZO "$DMG" >/dev/null
hdiutil verify "$DMG" | tail -2
ls -lh "$DMG"
shasum -a 256 "$DMG"
