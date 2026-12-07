#!/bin/bash
# TouchDock 빌드: build/TouchDock.app 생성 (Xcode 또는 Command Line Tools 필요)
set -euo pipefail
cd "$(dirname "$0")"

APP=TouchDock
BUILD=build
BUNDLE="$BUILD/$APP.app"
# ARCHS="x86_64 arm64" 로 유니버설 빌드 가능 (기본: 현재 Mac 아키텍처)
ARCHS="${ARCHS:-$(uname -m)}"
SDK="$(xcrun --sdk macosx --show-sdk-path)"

rm -rf "$BUNDLE"
mkdir -p "$BUNDLE/Contents/MacOS" "$BUNDLE/Contents/Resources"

BINS=()
for ARCH in $ARCHS; do
    echo "==> 컴파일 ($ARCH)"
    xcrun swiftc \
        -parse-as-library \
        -swift-version 5 \
        -O \
        -sdk "$SDK" \
        -target "$ARCH-apple-macos13.0" \
        -framework AppKit \
        -framework SwiftUI \
        -framework ServiceManagement \
        -framework ApplicationServices \
        Sources/*.swift \
        -o "$BUILD/$APP-$ARCH"
    BINS+=("$BUILD/$APP-$ARCH")
done
lipo -create "${BINS[@]}" -output "$BUNDLE/Contents/MacOS/$APP"
rm -f "${BINS[@]}"
lipo -info "$BUNDLE/Contents/MacOS/$APP"

cp Resources/Info.plist "$BUNDLE/Contents/Info.plist"

echo "==> 아이콘"
if [ ! -f "$BUILD/AppIcon.icns" ]; then
    ./Scripts/make_icon.sh "$BUILD" || echo "warning: 아이콘 생성 실패 (기본 아이콘 사용)"
fi
if [ -f "$BUILD/AppIcon.icns" ]; then
    cp "$BUILD/AppIcon.icns" "$BUNDLE/Contents/Resources/AppIcon.icns"
fi

echo "==> 서명 (ad-hoc)"
codesign --force --sign - --timestamp=none "$BUNDLE"
codesign --verify --verbose "$BUNDLE"

echo "==> 완료: $BUNDLE"
