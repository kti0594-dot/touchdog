# TouchDog

MacBook Pro 터치바를 시스템 전체에서 점유해 **Esc · 앱 Dock · 시스템 컨트롤 · 시계**를 보여 주는 메뉴바 앱입니다.
(Pock, MTMR, BetterTouchTool 계열) — macOS 13 이상, 터치바가 있는 Mac 전용.

```
┌─────┬──────────────────────────────────────────┬──────────┬───────────┬──────────┬───────┐
│ esc │ [고정 앱] │ [Dock 고정 앱] │ [실행 중 앱] →  │ ☀︎-  ☀︎+ │ 🔇 🔉 🔊 │ ⏮ ⏯ ⏭ │ 14:05 │
└─────┴──────────────────────────────────────────┴──────────┴───────────┴──────────┴───────┘
```

## 기능

- **왼쪽**: Esc 키 (CGEvent 키 이벤트)
- **가운데 앱 영역** (가로 스크롤, `NSScrubber`)
  - 사용자가 고른 고정 앱 → 구분선 → Dock 고정 앱(`com.apple.dock` `persistent-apps`) → 구분선 → 고정 안 된 실행 중 앱
  - 실행 중이면 아이콘 아래 점, 현재 앞에 있는 앱은 배경 하이라이트
  - 탭하면 앱 실행/전환. 앱 실행·종료·전환·숨김 시 자동 갱신, Dock 구성 변경은 5초마다 확인
  - 같은 앱은 한 번만 표시 (고정 앱 > Dock > 실행 중 순)
- **앱 아이콘 길게 누르기**: 숨기기 · 종료 · 강제 종료 · Finder에서 보기
- **fn 키**: 누르고 있는 동안 F1–F12
- **오른쪽**: 밝기 −/+, 음소거·볼륨 −/+ (길게 누르면 연속 조절), 이전·재생/정지·다음 (NX 시스템 정의 이벤트, subtype 8),
  선택 항목으로 스크린샷 · Mission Control · 화면 잠금, 시계(12/24시간)
- **Control Strip 아이콘**: ✕로 터치바를 닫은 뒤 Control Strip의 TouchDog 아이콘을 누르면 다시 열림
- **메뉴바 메뉴**: 터치바에 표시 / 설정… / 종료
- **설정 창 (SwiftUI)**
  - 일반: 실행 시 자동 표시, 로그인 시 자동 실행(`SMAppService`), Control Strip 숨기기, 손쉬운 사용 권한 상태
  - 터치바 항목: 항목별 켜기/끄기
  - 고정 앱: 추가 · 삭제 · 순서 변경(드래그/위·아래 버튼) · "Dock에서 가져오기"

## 설치 (pkg)

1. [배포 저장소 Releases](https://github.com/kti0594-dot/touchdog-updates/releases/latest)에서 `TouchDog-<버전>.pkg`를 내려받습니다.
   (릴리스 전 빌드는 [Actions](https://github.com/kti0594-dot/touchdog/actions/workflows/build.yml) › 실행 › **Artifacts**의 `TouchDog-pkg`)
2. `TouchDog-<버전>.pkg`를 엽니다. 서명되지 않은 pkg라 막히면 **시스템 설정 › 개인정보 보호 및 보안**에서 "그래도 열기"를 누릅니다.
3. 설치가 끝나면 TouchDog이 자동으로 실행됩니다. 손쉬운 사용 권한을 허용해 주세요.

pkg는 Intel·Apple Silicon 겸용(universal)이며 `/Applications/TouchDog.app`에 설치됩니다.
설치 전에 실행 중인 TouchDog을 종료하고, 설치 후 손쉬운 사용 권한을 초기화한 뒤 실행합니다.

## 자동 업데이트

- 실행 15초 뒤, 그 뒤로 하루 한 번 `https://github.com/kti0594-dot/touchdog-updates/releases/latest/download/latest.json`을 확인합니다.
  (설정 › 일반 › 업데이트에서 끄기 가능, 메뉴바 › "업데이트 확인…"으로 바로 확인)
- 새 버전이 있으면 알림: **설치 / 나중에 / 이 버전 건너뛰기**
- 설치를 누르면 pkg를 내려받아 `latest.json`의 **SHA-256**과 비교하고, 맞을 때만 관리자 암호를 받아 `installer`로 설치합니다.
  pkg가 기존 TouchDog을 종료하고 설치한 뒤 다시 실행합니다. 설치 로그: `~/Library/Logs/TouchDog-update.log`
- CI에 고정 자체 서명 인증서(`SIGNING_P12`)가 있으면 버전이 바뀌어도 서명 요구사항이 같아 **손쉬운 사용 권한이 유지**됩니다.
  (인증서로 서명된 버전을 처음 설치할 때 한 번만 다시 허용)

`latest.json` 형식:

```json
{
  "version": "1.0.2",
  "pkg_url": "https://github.com/kti0594-dot/touchdog-updates/releases/download/v1.0.2/TouchDog-1.0.2.pkg",
  "sha256": "…",
  "minimum_system_version": "13.0",
  "notes": "README의 해당 버전 변경 이력"
}
```

## 배포 (릴리스) 절차

저장소 구성: `touchdog`(비공개, 소스·CI) → `touchdog-updates`(공개, Releases만).

1. `Resources/Info.plist`의 `CFBundleShortVersionString`(과 `CFBundleVersion`)을 올리고, README 변경 이력에 `### <버전>` 항목을 씁니다.
2. 커밋해서 `main`에 push 합니다.
3. GitHub Actions가 빌드 → 실행 확인 → pkg → `latest.json` 생성 → `touchdog-updates`에 Release `v<버전>`을 만듭니다.
   이미 배포된 버전이면 건너뛰고, 변경 이력이 없으면 실패합니다.

필요한 저장소 시크릿 (`touchdog` › Settings › Secrets and variables › Actions):

| 이름 | 내용 |
| --- | --- |
| `UPDATES_TOKEN` | `touchdog-updates`에 Contents 읽기·쓰기 권한이 있는 fine-grained 토큰 (Release 생성용) |
| `SIGNING_P12` | 코드 서명용 자체 서명 인증서(.p12)의 base64 — Mac에서 `./Scripts/make_signing_cert.sh`로 생성 |
| `SIGNING_P12_PASSWORD` | 위 .p12 암호 |

## 소스에서 빌드 · 설치

Xcode 또는 Command Line Tools(`xcode-select --install`)가 필요합니다. Xcode 프로젝트 없이 `swiftc`로 바로 빌드합니다.

```bash
./install.sh
```

`build/TouchDog.app`을 빌드하고 → 실행 중인 TouchDog을 종료하고 → `/Applications/TouchDog.app`에 복사한 뒤 → 실행합니다.
빌드만 하려면:

```bash
./build.sh
```

## 권한

Esc · 밝기 · 볼륨 · 미디어 버튼은 키 이벤트를 보내므로 **손쉬운 사용** 권한이 필요합니다.
처음 실행할 때 요청 창이 뜨며, 설정 창 › 일반에서 상태를 볼 수 있습니다.

> 이 앱은 ad-hoc 서명이라 다시 빌드하면 코드 해시가 바뀌어 기존 허용이 무효가 됩니다.
> `install.sh`는 해시가 바뀐 경우 `tccutil reset Accessibility com.touchdog.TouchDog`으로 오래된 항목을 지우므로,
> 재설치 후에는 한 번 더 허용해 주세요.

## 구조

| 파일 | 역할 |
| --- | --- |
| `Sources/AppDelegate.swift` | `@main`, 메뉴바 아이콘·메뉴, 설정 창 |
| `Sources/TouchBarController.swift` | 시스템 모달 터치바 구성·표시·숨김, Control Strip 아이콘, 버튼 액션, 시계 |
| `Sources/AppStrip.swift` | 가운데 앱 영역 (`NSScrubber`), 아이콘 타일, 자동 갱신 |
| `Sources/AppCatalog.swift` | 고정 앱/Dock/실행 중 앱 목록 계산, 아이콘 캐시, 앱 실행 |
| `Sources/PrivateAPI.swift` | 비공개 API (`dlopen`/`dlsym`, objc 런타임) |
| `Sources/SystemKeys.swift` | Esc 키 / NX 시스템 정의 이벤트, 손쉬운 사용 권한 |
| `Sources/Updater.swift` | 자동 업데이트 (확인·다운로드·검증·설치) |
| `Sources/Settings.swift` | `UserDefaults` 기반 설정 |
| `Sources/SettingsView.swift` | SwiftUI 설정 창 |
| `Resources/Info.plist` | `LSUIElement`, 최소 macOS 13.0, 버전 |
| `Scripts/make_icon.*` | 앱 아이콘(icns) 생성 |
| `Scripts/make_pkg.sh`, `Scripts/pkg/` | pkg 생성, 설치 전·후 스크립트 |
| `Scripts/make_manifest.sh` | 릴리스용 `latest.json`·릴리스 노트 생성 |

### 사용하는 비공개 API

| API | 위치 | 용도 |
| --- | --- | --- |
| `+[NSTouchBar presentSystemModalTouchBar:placement:systemTrayItemIdentifier:]` (없으면 `…:systemTrayItemIdentifier:`) | AppKit | 시스템 전체 터치바 표시 (placement 1 = Control Strip 숨김) |
| `+[NSTouchBar dismissSystemModalTouchBar:]`, `minimizeSystemModalTouchBar:` | AppKit | 닫기 / 최소화 |
| `+[NSTouchBarItem addSystemTrayItem:]`, `removeSystemTrayItem:` | AppKit | Control Strip 아이콘 |
| `DFRElementSetControlStripPresenceForIdentifier` | DFRFoundation | Control Strip 아이콘 표시 |
| `DFRSystemModalShowsCloseBoxWhenFrontMost` | DFRFoundation | ✕ 닫기 버튼 표시 |
| `SACLockScreenImmediate` | login.framework | 화면 잠금 (없으면 ⌃⌘Q) |

모두 런타임에 찾아서 호출하므로, 없는 OS에서도 링크 오류 없이 실행되고 해당 기능만 동작하지 않습니다.

## 알려진 제한

- 비공개 API라 macOS 업데이트로 동작이 바뀔 수 있습니다.
- 버튼 길게 누르기(자동 반복)는 아직 없습니다. 탭할 때마다 한 단계씩 바뀝니다.
- ✕로 닫힌 사실은 앱이 알 수 없어, 메뉴의 "터치바에 표시" 체크가 잠시 실제와 다를 수 있습니다 (메뉴를 한 번 누르면 맞춰짐).

## 변경 이력

### 1.0.4 — 2026-12-07

- 밝기·볼륨 −/+ 버튼을 길게 누르면 연속 조절
- 앱 아이콘을 길게 누르면 그 자리에 동작 버튼: 숨기기(보이기) · 종료 · 강제 종료 · Finder에서 보기
  (실행 중이 아니면 열기 · Finder에서 보기, 6초 뒤 또는 ‹ 버튼으로 돌아감)
- fn 키를 누르고 있는 동안 터치바에 F1–F12 표시 (설정 › 터치바 항목 › fn 키에서 끄기 가능)
- 앱 아이콘 크기(16–28)와 칸 너비(30–56) 조절 (설정 › 터치바 항목 › 앱 아이콘)

### 1.0.3 — 2026-12-07

- 메뉴바 아이콘 숨기기 옵션 (설정 › 일반 › 메뉴바)
  - 숨긴 상태에서는 Spotlight·Launchpad에서 TouchDog을 한 번 더 실행하면 설정 창이 열림
- pkg가 설치된 앱의 버전 번호와 상관없이 항상 덮어쓰도록 변경

### 1.0.2 — 2026-12-07

- **자동 업데이트**
  - 실행 시와 하루 한 번 공개 배포 저장소(`touchdog-updates`)의 `latest.json` 확인, 메뉴바 "업데이트 확인…"
  - 알림에서 설치 / 나중에 / 이 버전 건너뛰기, 설정 창에 자동 확인 켜기·끄기·상태·지금 확인
  - pkg 다운로드 → SHA-256 검증 → 관리자 암호로 설치 → 자동 재실행
- 배포: 버전을 올려 `main`에 push 하면 CI가 `touchdog-updates`에 Release(pkg + latest.json)를 올림
- 고정 자체 서명 인증서로 서명할 수 있게 함 → 업데이트 후에도 손쉬운 사용 권한 유지
  (pkg는 ad-hoc 서명일 때만 매번, 인증서 서명이면 처음 한 번만 권한을 초기화)

### 1.0.1 — 2026-12-07

- 앱 이름을 **TouchDock → TouchDog**으로 변경
  - 번들 ID `com.touchdock.TouchDock` → `com.touchdog.TouchDog`, 앱 경로 `/Applications/TouchDog.app`
  - 처음 실행할 때 TouchDock의 설정(항목 켜기·끄기, 고정 앱 등)을 자동으로 가져옴
  - pkg 설치 시 이전 `/Applications/TouchDock.app`을 종료·삭제하고 그 손쉬운 사용 권한 항목을 정리
- 손쉬운 사용 권한은 번들 ID가 바뀌어 한 번 다시 허용해야 함
- 로그인 시 자동 실행을 쓰고 있었다면 설정 창에서 다시 켜야 함

### 1.0.0 — 2026-12-07

첫 릴리스 (당시 이름 TouchDock).

- 메뉴바 전용(`LSUIElement`) 앱, macOS 13 이상
- 시스템 전체 터치바 점유 (비공개 API를 `dlopen`/`dlsym`·objc 런타임으로 호출), ✕ 닫기 버튼
- Control Strip 아이콘으로 닫은 뒤 다시 열기, 잠자기에서 깨어날 때 자동 복구
- 왼쪽 Esc 키
- 가운데 앱 영역: 고정 앱 / Dock 고정 앱 / 실행 중 앱, 실행 점·앞 앱 하이라이트, 탭으로 실행·전환, 자동 갱신
- 오른쪽: 밝기, 볼륨·음소거, 미디어, (선택) 스크린샷·Mission Control·화면 잠금, 시계(12/24시간)
- 메뉴바 메뉴: 터치바에 표시 / 설정 / 종료
- SwiftUI 설정 창: 항목별 켜기·끄기, 고정 앱 추가·삭제·순서 변경, Dock에서 가져오기,
  실행 시 자동 표시, 로그인 시 자동 실행(`SMAppService`), Control Strip 숨기기, 손쉬운 사용 권한 상태
- `.pkg` 설치 파일 (universal, GitHub Actions에서 빌드·실행 확인 후 생성)
- `build.sh` / `install.sh`: `swiftc` 직접 빌드, ad-hoc 서명, `/Applications` 설치·실행, 서명 변경 시 손쉬운 사용 권한 초기화
