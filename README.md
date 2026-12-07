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
- **오른쪽**: 밝기 −/+, 음소거·볼륨 −/+, 이전·재생/정지·다음 (NX 시스템 정의 이벤트, subtype 8),
  선택 항목으로 스크린샷 · Mission Control · 화면 잠금, 시계(12/24시간)
- **Control Strip 아이콘**: ✕로 터치바를 닫은 뒤 Control Strip의 TouchDog 아이콘을 누르면 다시 열림
- **메뉴바 메뉴**: 터치바에 표시 / 설정… / 종료
- **설정 창 (SwiftUI)**
  - 일반: 실행 시 자동 표시, 로그인 시 자동 실행(`SMAppService`), Control Strip 숨기기, 손쉬운 사용 권한 상태
  - 터치바 항목: 항목별 켜기/끄기
  - 고정 앱: 추가 · 삭제 · 순서 변경(드래그/위·아래 버튼) · "Dock에서 가져오기"

## 설치 (pkg)

1. [Actions](https://github.com/kti0594-dot/touchdog/actions/workflows/build.yml)에서 가장 최근 성공한 실행을 열고, 아래 **Artifacts**의 `TouchDog-pkg`를 내려받아 압축을 풉니다.
2. `TouchDog-<버전>.pkg`를 엽니다. 서명되지 않은 pkg라 막히면 **시스템 설정 › 개인정보 보호 및 보안**에서 "그래도 열기"를 누릅니다.
3. 설치가 끝나면 TouchDog이 자동으로 실행됩니다. 손쉬운 사용 권한을 허용해 주세요.

pkg는 Intel·Apple Silicon 겸용(universal)이며 `/Applications/TouchDog.app`에 설치됩니다.
설치 전에 실행 중인 TouchDog을 종료하고, 설치 후 손쉬운 사용 권한을 초기화한 뒤 실행합니다.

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
| `Sources/Settings.swift` | `UserDefaults` 기반 설정 |
| `Sources/SettingsView.swift` | SwiftUI 설정 창 |
| `Resources/Info.plist` | `LSUIElement`, 최소 macOS 13.0, 버전 |
| `Scripts/make_icon.*` | 앱 아이콘(icns) 생성 |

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

### 1.1.0 — 2026-12-07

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
