#!/bin/bash
# build/latest.json, build/notes.md 생성: make_manifest.sh <배포 저장소 owner/repo>
set -euo pipefail
cd "$(dirname "$0")/.."
REPO="${1:?배포 저장소 (owner/repo)}"
VERSION="$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' Resources/Info.plist)"
MIN_OS="$(/usr/libexec/PlistBuddy -c 'Print LSMinimumSystemVersion' Resources/Info.plist)"
PKG="build/TouchDog-$VERSION.pkg"
[ -f "$PKG" ] || { echo "$PKG 없음"; exit 1; }

# README 의 "### <버전>" 변경 이력을 릴리스 노트로
awk -v v="### $VERSION" 'index($0,v)==1{f=1;next} /^### /{f=0} f' README.md | sed '/./,$!d' > build/notes.md
[ -s build/notes.md ] || { echo "README 에 $VERSION 변경 이력이 없습니다"; exit 1; }

SHA="$(shasum -a 256 "$PKG" | awk '{print $1}')"
URL="https://github.com/$REPO/releases/download/v$VERSION/TouchDog-$VERSION.pkg"
python3 - "$VERSION" "$URL" "$SHA" "$MIN_OS" > build/latest.json <<'PY'
import json, sys
version, url, sha, min_os = sys.argv[1:5]
notes = open("build/notes.md", encoding="utf-8").read().strip()
print(json.dumps({"version": version, "pkg_url": url, "sha256": sha,
                  "minimum_system_version": min_os, "notes": notes},
                 ensure_ascii=False, indent=2))
PY
cat build/latest.json
