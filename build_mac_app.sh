#!/bin/bash
# Build CamRecovery15 v0.5.4 macOS Apple Silicon .app from upstream source.
# Requires: Xcode Command Line Tools, Python 3.13+, libusb 1.0 dylib,
# and an upstream alpha-recovery-tools v0.5.4 checkout.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
BASE="${CAMRECOVERY_WORKSPACE:-$(cd "$SCRIPT_DIR/.." && pwd)}"
REPO="${CAMRECOVERY_REPO:-$BASE/alpha-recovery-tools}"
PYPREFIX="${CAMRECOVERY_PYTHON_PREFIX:-/Users/sumu/.workbuddy/binaries/python/versions/3.13.12}"
LIBUSB="${CAMRECOVERY_LIBUSB:-$BASE/.local/libusb/lib}"
APP="${CAMRECOVERY_APP:-$BASE/CamRecovery15-v0.5.4-macOS-arm64.app}"
OFFICIAL_INT="${CAMRECOVERY_OFFICIAL_INTERNAL:-/Volumes/CamRecovery15/CamRecovery15.app/Contents/Resources/worker/_internal}"

if [ ! -d "$REPO/native" ]; then
  echo "未找到上游源码: $REPO" >&2
  echo "请先执行: git clone --recursive https://github.com/happyfrog2026/alpha-recovery-tools.git \"$REPO\"" >&2
  exit 1
fi
if [ ! -x "$PYPREFIX/bin/python3.13" ]; then
  PYPREFIX="$(dirname "$(dirname "$(command -v python3)")")"
fi
PY="$PYPREFIX/bin/python3.13"
[ -x "$PY" ] || PY="$PYPREFIX/bin/python3"

CONTENTS="$APP/Contents"
RES="$CONTENTS/Resources"
RUNTIME="$RES/runtime"

echo "[1/7] 编译 SwiftUI 前端 (v0.5.4)"
mkdir -p "$REPO/.local"
(
  cd "$REPO"
  swiftc -parse-as-library -swift-version 5 \
    -framework SwiftUI -framework AppKit \
    native/CameraRecoveryApp.swift -o .local/CameraRecoveryApp
)

echo "[2/7] 创建 bundle 目录"
mkdir -p "$CONTENTS/MacOS" "$RES/artwork" "$RES/worker" \
         "$RUNTIME/python/bin" "$RUNTIME/python/lib/python3.13" \
         "$RUNTIME/lib" "$RUNTIME/app"
cp "$REPO/.local/CameraRecoveryApp" "$CONTENTS/MacOS/CameraRecoveryApp"
cp "$REPO"/docs/design/wiring-options/*.png "$RES/artwork/"

echo "[3/7] 嵌入可移植 Python 运行时"
cp "$PYPREFIX/bin/python3.13" "$RUNTIME/python/bin/"
cp "$PYPREFIX/lib/libpython3.13.dylib" "$RUNTIME/python/lib/"
rsync -a --exclude 'site-packages' --exclude '__pycache__' --exclude 'test' \
  "$PYPREFIX/lib/python3.13/" "$RUNTIME/python/lib/python3.13/"
mkdir -p "$RUNTIME/python/lib/python3.13/site-packages"
for pkg in cryptography cryptography-46.0.7.dist-info cffi cffi-2.1.1.dist-info \
           _cffi_backend.cpython-313-darwin.so pycparser pycparser-3.12.dist-info \
           serial pyserial-3.5.dist-info usb pyusb-1.3.1.dist-info \
           PySquashfsImage PySquashfsImage-0.9.0.dist-info \
           numpy numpy-2.3.5.dist-info; do
  cp -R "$REPO/.venv/lib/python3.13/site-packages/$pkg" \
    "$RUNTIME/python/lib/python3.13/site-packages/"
done

echo "[4/7] 嵌入 libusb 与后端源码"
cp "$LIBUSB/libusb-1.0.0.dylib" "$RUNTIME/lib/"
ln -sf libusb-1.0.0.dylib "$RUNTIME/lib/libusb-1.0.dylib"
cp -R "$REPO/recovery_tool" "$RUNTIME/app/"
cp -R "$REPO/third_party" "$RUNTIME/app/"
mkdir -p "$RUNTIME/app/tools"
cp "$REPO/tools/prepare_resources.py" "$REPO/tools/upstream_resources.json" "$RUNTIME/app/tools/"
cp -R "$REPO/ILCE-7M4-RE" "$RUNTIME/app/"
cp "$REPO/LICENSE" "$REPO/THIRD_PARTY_NOTICES.md" "$REPO/README.md" "$RUNTIME/app/"

# 合并官方发布包中已打包的相机固件资源（源码仓库不含 Sony 官方 DAT 提取产物）
if [ -d "$OFFICIAL_INT" ]; then
  echo "    合并官方运行资源: $OFFICIAL_INT"
  cp -R "$OFFICIAL_INT/recovery_tool/stock_assets" "$RUNTIME/app/recovery_tool/"
  cp -R "$OFFICIAL_INT/recovery_tool/nor_assets" "$RUNTIME/app/recovery_tool/"
  cp "$OFFICIAL_INT/recovery_tool/nor_rebuild_runner.sh.in" "$RUNTIME/app/recovery_tool/"
  mkdir -p "$RUNTIME/app/recovery_tool/nor_assets/bin" "$RUNTIME/nor_tools"
  cp "$OFFICIAL_INT/nor_tools/mksquashfs" "$RUNTIME/app/recovery_tool/nor_assets/bin/"
  cp "$OFFICIAL_INT/nor_tools/mksquashfs" "$RUNTIME/nor_tools/"
  cp -R "$OFFICIAL_INT/ILCE-7M4-RE/." "$RUNTIME/app/ILCE-7M4-RE/"
fi

echo "[5/7] 生成 worker 启动脚本"
cat > "$RES/worker/CameraRecoveryWorker" <<'EOF'
#!/bin/sh
# CamRecovery15 bundled Python worker launcher (v0.5.4)
CONTENTS="$(cd "$(dirname "$0")/../.." && pwd)"
RUNTIME="$CONTENTS/Resources/runtime"
export DYLD_LIBRARY_PATH="$RUNTIME/lib${DYLD_LIBRARY_PATH:+:$DYLD_LIBRARY_PATH}"
export PYTHONHOME="$RUNTIME/python"
export PYTHONPATH="$RUNTIME/app"
export PYTHONUTF8=1
export PYTHONNOUSERSITE=1
cd "$RUNTIME/app" || exit 1
exec "$RUNTIME/python/bin/python3.13" -m recovery_tool.task_worker "$@"
EOF
chmod +x "$RES/worker/CameraRecoveryWorker"

echo "[6/7] 生成 Info.plist 与 AppIcon"
cat > "$CONTENTS/Info.plist" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleDevelopmentRegion</key><string>zh_CN</string>
  <key>CFBundleDisplayName</key><string>CamRecovery15</string>
  <key>CFBundleExecutable</key><string>CameraRecoveryApp</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>CFBundleIdentifier</key><string>local.camrecovery15.app</string>
  <key>CFBundleInfoDictionaryVersion</key><string>6.0</string>
  <key>CFBundleName</key><string>CamRecovery15</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>0.5.4</string>
  <key>CFBundleVersion</key><string>0.5.4</string>
  <key>LSMinimumSystemVersion</key><string>13.0</string>
  <key>NSHighResolutionCapable</key><true/>
  <key>NSSupportsAutomaticGraphicsSwitching</key><true/>
  <key>NSPrincipalClass</key><string>NSApplication</string>
</dict>
</plist>
EOF

ICONSET="$BASE/.local/AppIcon.iconset"
rm -rf "$ICONSET"
mkdir -p "$ICONSET"
"$PYPREFIX/bin/python3" - <<'PY'
from PIL import Image, ImageDraw
import os
size = 1024
img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
d = ImageDraw.Draw(img)
d.rounded_rectangle((40, 40, 984, 984), radius=220, fill=(24, 34, 54, 255))
d.rounded_rectangle((170, 250, 854, 760), radius=90, outline=(110, 200, 255, 255), width=28)
d.rounded_rectangle((310, 190, 540, 270), radius=28, fill=(110, 200, 255, 255))
d.ellipse((420, 350, 660, 590), outline=(255, 190, 92, 255), width=34)
d.ellipse((480, 410, 600, 530), fill=(255, 190, 92, 255))
d.rounded_rectangle((360, 640, 664, 710), radius=24, fill=(110, 200, 255, 255))
img.save("/Users/sumu/WorkBuddy/2026-12-31-18-19-45/.local/AppIcon-1024.png")
PY
for s in 16 32 64 128 256 512; do
  sips -z $s $s "$BASE/.local/AppIcon-1024.png" --out "$ICONSET/icon_${s}x${s}.png" >/dev/null
  s2=$((s * 2))
  sips -z $s2 $s2 "$BASE/.local/AppIcon-1024.png" --out "$ICONSET/icon_${s}x${s}@2x.png" >/dev/null
done
iconutil -c icns "$ICONSET" -o "$RES/AppIcon.icns"

echo "[7/7] 校验内置资源路径并 ad-hoc 签名"
PYTHONHOME="$RUNTIME/python" PYTHONPATH="$RUNTIME/app" \
  "$RUNTIME/python/bin/python3.13" -c '
from pathlib import Path
from recovery_tool import board_install, task_backend, nor_resources
root = Path(board_install.default_uf2()).parents[3]
for label, path in [("RP2040 UF2", board_install.default_uf2()),
                    ("Fastboot payload", task_backend.DEFAULT_PAYLOAD),
                    ("BootROM", root / "bootrom/CXD90057_Mira_0xFFFF0000.bin"),
                    ("ESRAM", root / "emmc_boot/esram_0xfe040000.bin"),
                    ("mksquashfs", nor_resources.ASSET_DIR / "bin" / "mksquashfs")]:
    print(" ", label, "->", path)
    assert path.is_file(), f"missing: {path}"
'
find "$APP" -name '*.dylib' -o -name '*.so' | while read -r f; do
  codesign --force --sign - "$f" >/dev/null 2>&1 || true
done
codesign --force --deep --sign - "$APP"

echo "完成: $APP"
du -sh "$APP"
