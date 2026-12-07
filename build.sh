#!/bin/bash
# TouchDog 빌드: build/TouchDog.app 생성 (Xcode 또는 Command Line Tools 필요)
set -euo pipefail
cd "$(dirname "$0")"

APP=TouchDog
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

# SIGN_IDENTITY 를 주면 그 인증서로 서명 (CI: 고정 자체 서명 인증서 → 업데이트해도 손쉬운 사용 권한 유지)
SIGN_IDENTITY="${SIGN_IDENTITY:--}"
echo "==> 서명 (${SIGN_IDENTITY})"
codesign --force --sign "$SIGN_IDENTITY" --timestamp=none "$BUNDLE"
codesign -d -r- "$BUNDLE" 2>&1 | grep designated || true
codesign --verify --verbose "$BUNDLE"

echo "==> 완료: $BUNDLE"
