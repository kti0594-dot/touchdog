#!/bin/bash
# 빌드 → /Applications 설치 → 실행
set -euo pipefail
cd "$(dirname "$0")"

APP=TouchDog
BUNDLE_ID=com.touchdog.TouchDog
DEST="/Applications/$APP.app"

./build.sh

cdhash() { codesign -dvvv "$1" 2>&1 | awk -F= '/^CDHash=/{print $2; exit}'; }

OLD_HASH=""
if [ -d "$DEST" ]; then OLD_HASH="$(cdhash "$DEST")"; fi
NEW_HASH="$(cdhash "build/$APP.app")"

echo "==> 실행 중인 $APP 종료"
pkill -x "$APP" 2>/dev/null || true
for _ in 1 2 3 4 5 6 7 8 9 10; do
    pgrep -x "$APP" >/dev/null || break
    sleep 0.3
done

# 이전 이름(TouchDock) 앱 정리
if [ -d "/Applications/TouchDock.app" ]; then
    echo "==> 이전 TouchDock.app 제거"
    pkill -x TouchDock 2>/dev/null || true
    rm -rf "/Applications/TouchDock.app"
    tccutil reset Accessibility com.touchdock.TouchDock || true
fi

echo "==> $DEST 에 설치"
rm -rf "$DEST"
cp -R "build/$APP.app" "$DEST"

# ad-hoc 서명은 빌드마다 코드 해시가 바뀌어 기존 손쉬운 사용 허용이 무효가 된다.
# (설정에는 켜져 있는데 실제로는 동작하지 않는 상태) → 해시가 바뀐 경우에만 초기화.
if [ -n "$OLD_HASH" ] && [ "$OLD_HASH" != "$NEW_HASH" ]; then
    echo "==> 코드 서명이 바뀌어 손쉬운 사용 권한을 초기화합니다 (실행 후 다시 허용해 주세요)"
    tccutil reset Accessibility "$BUNDLE_ID" || true
fi

echo "==> 실행"
open "$DEST"
echo "==> 완료"
