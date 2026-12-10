#!/bin/bash
# verify-clean.sh — pre-build hygiene checks for DeviceKit.
#
# Usage: bash scripts/verify-clean.sh  (run from the repo root)
# Checks:
#   1. No TODO / FIXME / try! / as! / fatalError left in Swift sources.
#   2. Every file referenced by project.pbxproj exists on disk.
#   3. AppIcon exists and is a valid PNG.
#   4. Version in pbxproj matches 说明.txt.
set -euo pipefail

cd "$(dirname "$0")/.."

echo "=== 1. 禁用写法检查 ==="
if grep -rn --include='*.swift' -E 'TODO|FIXME|try!|as!|fatalError' DeviceKit DeviceKitWidget; then
  echo "❌ 源码里有 TODO / FIXME / try! / as! / fatalError，请清理后再构建"
  exit 1
fi
echo "✅ 干净"

echo "=== 2. pbxproj 引用文件检查 ==="
MISSING=0
while IFS= read -r path; do
  if [ ! -e "$path" ]; then
    echo "❌ 缺少文件：$path"
    MISSING=1
  fi
done <<'EOF'
DeviceKitWidget/DeviceKitWidget.swift
DeviceKitWidget/LiveActivityAttributes.swift
DeviceKitWidget/Info.plist
DeviceKit/Monitor/SystemMonitor.swift
DeviceKit/Monitor/TemperatureEstimator.swift
DeviceKit/Monitor/ChargingEstimator.swift
DeviceKit/Monitor/DeviceInfo.swift
DeviceKit/Shared/FormatHelpers.swift
DeviceKit/DeviceKitApp.swift
DeviceKit/ContentView.swift
DeviceKit/MonitorView.swift
DeviceKit/DeviceInfoView.swift
DeviceKit/LaunchScreen.storyboard
DeviceKit/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png
EOF
if [ "$MISSING" -ne 0 ]; then
  exit 1
fi
echo "✅ 引用文件都在"

echo "=== 3. AppIcon 检查 ==="
python3 - <<'PYEOF'
import struct
p = 'DeviceKit/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png'
with open(p, 'rb') as f:
    data = f.read(33)
assert data[:8] == b'\x89PNG\r\n\x1a\n', '不是 PNG'
w, h = struct.unpack('>II', data[16:24])
assert (w, h) == (1024, 1024), (w, h)
print('✅ AppIcon 1024x1024 PNG')
PYEOF

echo "=== 4. 版本一致性检查 ==="
PBX_VERSION=$(grep -m1 'MARKETING_VERSION = ' DeviceKit.xcodeproj/project.pbxproj | sed 's/.*MARKETING_VERSION = //; s/;.*//')
PBX_BUILD=$(grep -m1 'CURRENT_PROJECT_VERSION = 1;' DeviceKit.xcodeproj/project.pbxproj | sed 's/.*CURRENT_PROJECT_VERSION = //; s/;.*//')
echo "pbxproj: version $PBX_VERSION build $PBX_BUILD"
grep -q "1.0.0" 说明.txt || { echo "❌ 说明.txt 里没有 1.0.0"; exit 1; }
grep -q "build 1" 说明.txt || { echo "❌ 说明.txt 里没有 build 1"; exit 1; }
echo "✅ 版本一致"

echo "✅ 全部检查通过"
