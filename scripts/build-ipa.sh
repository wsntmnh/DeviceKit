#!/bin/bash
# build-ipa.sh — build DeviceKit (app + widget extension) unsigned and
# package it as an unsigned IPA.
#
# Usage: bash scripts/build-ipa.sh  (run from the repo root)
# Output: build/DeviceKit-unsigned.ipa
set -euo pipefail

cd "$(dirname "$0")/.."

echo "=== Build unit tests (compile check; no simulator on this runner) ==="
xcodebuild build-for-testing -project DeviceKit.xcodeproj \
  -scheme DeviceKit \
  -configuration Debug \
  -sdk iphoneos \
  -derivedDataPath build/dd-test \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGNING_REQUIRED=NO \
  CODE_SIGN_IDENTITY="" \
  | tail -30

echo "=== Build (unsigned app bundle, Release) ==="
xcodebuild -project DeviceKit.xcodeproj \
  -scheme DeviceKit \
  -configuration Release \
  -sdk iphoneos \
  -derivedDataPath build/dd \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGNING_REQUIRED=NO \
  CODE_SIGN_IDENTITY="" \
  build

echo "=== Package Payload ==="
APP_PATH="build/dd/Build/Products/Release-iphoneos/DeviceKit.app"
if [ ! -d "$APP_PATH" ]; then
  echo "❌ 找不到 $APP_PATH"
  exit 1
fi
if [ ! -d "$APP_PATH/PlugIns/DeviceKitWidget.appex" ]; then
  echo "❌ 小组件未嵌进 App（缺少 PlugIns/DeviceKitWidget.appex）"
  exit 1
fi
mkdir -p build/Payload
rm -rf build/Payload/DeviceKit.app
cp -R "$APP_PATH" build/Payload/
cd build
rm -f DeviceKit-unsigned.ipa
zip -qr DeviceKit-unsigned.ipa Payload
ls -lh DeviceKit-unsigned.ipa
echo "✅ build/DeviceKit-unsigned.ipa"
