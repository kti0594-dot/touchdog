#!/bin/bash
# build/TouchDog.app → build/TouchDog-<버전>.pkg (/Applications 에 설치)
set -euo pipefail
cd "$(dirname "$0")/.."

APP=TouchDog
BUNDLE="build/$APP.app"
VERSION="$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' Resources/Info.plist)"
[ -d "$BUNDLE" ] || { echo "먼저 ./build.sh 를 실행하세요"; exit 1; }

ROOT="build/pkgroot"
rm -rf "$ROOT"
mkdir -p "$ROOT/Applications"
cp -R "$BUNDLE" "$ROOT/Applications/"

# 다른 위치에 있는 TouchDog.app 으로 설치가 옮겨지지 않도록 relocatable 끔
pkgbuild --analyze --root "$ROOT" build/component.plist
plutil -replace 0.BundleIsRelocatable -bool NO build/component.plist
# 설치된 쪽 버전 번호가 더 높아도 덮어쓰기 (버전 번호를 다시 매긴 경우 대비)
plutil -replace 0.BundleIsVersionChecked -bool NO build/component.plist

chmod +x Scripts/pkg/preinstall Scripts/pkg/postinstall
pkgbuild \
    --root "$ROOT" \
    --component-plist build/component.plist \
    --scripts Scripts/pkg \
    --identifier com.touchdog.TouchDog.pkg \
    --version "$VERSION" \
    --install-location / \
    "build/$APP-component.pkg"

productbuild \
    --package "build/$APP-component.pkg" \
    --identifier com.touchdog.TouchDog.installer \
    --version "$VERSION" \
    "build/$APP-$VERSION.pkg"

rm -rf "$ROOT" "build/$APP-component.pkg" build/component.plist
pkgutil --check-signature "build/$APP-$VERSION.pkg" || true
echo "==> 완료: build/$APP-$VERSION.pkg"
