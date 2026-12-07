import AppKit
import ServiceManagement
import SwiftUI
import UniformTypeIdentifiers

@MainActor
struct SettingsView: View {
    @ObservedObject var settings: Settings

    var body: some View {
        TabView {
            GeneralTab(settings: settings)
                .tabItem { Label("일반", systemImage: "gearshape") }
            ItemsTab(settings: settings)
                .tabItem { Label("터치바 항목", systemImage: "rectangle.split.3x1") }
            PinnedAppsTab(settings: settings)
                .tabItem { Label("고정 앱", systemImage: "pin") }
        }
        .padding()
        .frame(width: 540, height: 500)
    }
}

// MARK: - 일반

@MainActor
struct GeneralTab: View {
    @ObservedObject var settings: Settings
    @State private var loginStatus: SMAppService.Status = SMAppService.mainApp.status
    @State private var loginError: String?
    @State private var axTrusted: Bool = Accessibility.isTrusted
    @ObservedObject private var updater = Updater.shared
    private let poll = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    private var version: String {
        let info = Bundle.main.infoDictionary
        let short = info?["CFBundleShortVersionString"] as? String ?? "?"
        let build = info?["CFBundleVersion"] as? String ?? "?"
        return "\(short) (\(build))"
    }

    var body: some View {
        Form {
            Section("시작") {
                Toggle("실행 시 터치바에 자동 표시", isOn: $settings.autoPresent)
                Toggle("로그인 시 자동 실행", isOn: Binding(
                    get: { loginStatus == .enabled || loginStatus == .requiresApproval },
                    set: { setLoginItem($0) }
                ))
                if loginStatus == .requiresApproval {
                    HStack {
                        Text("시스템 설정 › 일반 › 로그인 항목에서 허용이 필요합니다.")
                            .font(.caption)
                        Spacer()
                        Button("열기") { SMAppService.openSystemSettingsLoginItems() }
                    }
                }
                if let loginError {
                    Text(loginError).font(.caption).foregroundColor(.red)
                }
            }

            Section("메뉴바") {
                Toggle("메뉴바에 아이콘 표시", isOn: $settings.showMenuBarIcon)
                if !settings.showMenuBarIcon {
                    Text("아이콘이 없을 때는 Launchpad·Spotlight·응용 프로그램 폴더에서 TouchDog을 한 번 더 실행하면 이 설정 창이 열립니다.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }

            Section("터치바") {
                Toggle("Control Strip 숨기기 (전체 너비 사용)", isOn: $settings.hideControlStrip)
                Text("✕ 로 닫은 뒤에는 Control Strip의 TouchDog 아이콘을 눌러 다시 열 수 있습니다.")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            Section("업데이트") {
                Toggle("자동으로 업데이트 확인 (하루 한 번)", isOn: $settings.autoCheckUpdates)
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(updater.status.isEmpty ? "현재 버전 \(updater.currentVersion)" : updater.status)
                        if let last = updater.lastCheck {
                            Text("마지막 확인: \(last.formatted(date: .abbreviated, time: .shortened))")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                    Spacer()
                    if updater.isBusy { ProgressView().controlSize(.small) }
                    Button("지금 확인") { updater.checkForUpdates(userInitiated: true) }
                        .disabled(updater.isBusy)
                }
                Link("릴리스 페이지 열기", destination: Updater.releasesPage)
                    .font(.caption)
            }

            Section("손쉬운 사용 권한") {
                HStack {
                    Image(systemName: axTrusted ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                        .foregroundColor(axTrusted ? Color.green : Color.orange)
                    Text(axTrusted ? "허용됨" : "허용되지 않음 — Esc·밝기·볼륨·미디어 버튼이 동작하지 않습니다")
                }
                if !axTrusted {
                    HStack {
                        Button("권한 요청") { Accessibility.requestPrompt() }
                        Button("시스템 설정 열기") { Accessibility.openSettings() }
                    }
                }
            }

            Section {
                HStack {
                    Text("버전")
                    Spacer()
                    Text(version).foregroundColor(.secondary)
                }
            }
        }
        .formStyle(.grouped)
        .onReceive(poll) { _ in
            axTrusted = Accessibility.isTrusted
            loginStatus = SMAppService.mainApp.status
        }
    }

    private func setLoginItem(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            loginError = nil
        } catch {
            loginError = "로그인 항목 변경 실패: \(error.localizedDescription)"
        }
        loginStatus = SMAppService.mainApp.status
    }
}

// MARK: - 터치바 항목

@MainActor
struct ItemsTab: View {
    @ObservedObject var settings: Settings

    var body: some View {
        Form {
            Section("왼쪽") {
                Toggle("Esc 키", isOn: $settings.showEsc)
            }
            Section("가운데 (앱 영역)") {
                Toggle("고정 앱", isOn: $settings.showPinnedApps)
                Toggle("Dock 고정 앱", isOn: $settings.showDock)
                Toggle("실행 중인 앱 (Dock에 고정 안 된 앱)", isOn: $settings.showRunningApps)
            }
            Section("앱 아이콘") {
                HStack {
                    Text("아이콘 크기")
                    Slider(value: $settings.appIconSize, in: 16...28, step: 1)
                    Text("\(Int(settings.appIconSize))").monospacedDigit().frame(width: 28, alignment: .trailing)
                }
                HStack {
                    Text("칸 너비 (간격)")
                    Slider(value: $settings.appTileWidth, in: 30...56, step: 2)
                    Text("\(Int(settings.appTileWidth))").monospacedDigit().frame(width: 28, alignment: .trailing)
                }
                Text("아이콘을 길게 누르면 숨기기 · 종료 · 강제 종료 · Finder에서 보기 버튼이 나타납니다.")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            Section("fn 키") {
                Toggle("fn 키를 누르고 있는 동안 F1–F12 표시", isOn: $settings.fnShowsFunctionKeys)
            }
            Section("오른쪽") {
                Toggle("밝기 − / + (길게 누르면 연속 조절)", isOn: $settings.showBrightness)
                Toggle("음소거 · 볼륨 − / + (길게 누르면 연속 조절)", isOn: $settings.showVolume)
                Toggle("이전 · 재생/정지 · 다음", isOn: $settings.showMedia)
                Toggle("스크린샷", isOn: $settings.showScreenshot)
                Toggle("Mission Control", isOn: $settings.showMissionControl)
                Toggle("화면 잠금", isOn: $settings.showLock)
                Toggle("시계", isOn: $settings.showClock)
                Toggle("24시간제", isOn: $settings.clock24Hour)
                    .disabled(!settings.showClock)
            }
        }
        .formStyle(.grouped)
    }
}

// MARK: - 고정 앱

@MainActor
struct PinnedAppsTab: View {
    @ObservedObject var settings: Settings
    @State private var selection = Set<String>()

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("가운데 영역 맨 앞에 표시할 앱입니다. 드래그하거나 위/아래 버튼으로 순서를 바꿀 수 있습니다.")
                .font(.caption)
                .foregroundColor(.secondary)

            List(selection: $selection) {
                ForEach(settings.pinnedApps, id: \.self) { path in
                    HStack(spacing: 8) {
                        Image(nsImage: AppCatalog.shared.icon(forPath: path))
                            .resizable()
                            .frame(width: 20, height: 20)
                        Text(AppCatalog.shared.displayName(forPath: path))
                        Spacer()
                        if !FileManager.default.fileExists(atPath: path) {
                            Text("찾을 수 없음").font(.caption).foregroundColor(.red)
                        }
                    }
                    .tag(path)
                }
                .onMove { from, to in
                    settings.pinnedApps.move(fromOffsets: from, toOffset: to)
                }
                .onDelete { offsets in
                    settings.pinnedApps.remove(atOffsets: offsets)
                }
            }
            .frame(minHeight: 280)

            HStack {
                Button { addApps() } label: { Label("추가…", systemImage: "plus") }
                Button { removeSelected() } label: { Label("삭제", systemImage: "minus") }
                    .disabled(selection.isEmpty)
                Button { moveSelected(by: -1) } label: { Image(systemName: "arrow.up") }
                    .disabled(selection.count != 1)
                Button { moveSelected(by: 1) } label: { Image(systemName: "arrow.down") }
                    .disabled(selection.count != 1)
                Spacer()
                Button { settings.importFromDock() } label: {
                    Label("Dock에서 가져오기", systemImage: "square.and.arrow.down")
                }
            }
        }
        .padding(.horizontal, 4)
    }

    private func addApps() {
        let panel = NSOpenPanel()
        panel.title = "고정할 앱 선택"
        panel.allowedContentTypes = [.application]
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        panel.canChooseFiles = true
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        guard panel.runModal() == .OK else { return }
        var list = settings.pinnedApps
        for url in panel.urls {
            let path = url.standardizedFileURL.path
            if !list.contains(path) { list.append(path) }
        }
        settings.pinnedApps = list
    }

    private func removeSelected() {
        settings.pinnedApps.removeAll { selection.contains($0) }
        selection.removeAll()
    }

    private func moveSelected(by delta: Int) {
        guard selection.count == 1, let path = selection.first,
              let index = settings.pinnedApps.firstIndex(of: path) else { return }
        let target = index + delta
        guard settings.pinnedApps.indices.contains(target) else { return }
        settings.pinnedApps.swapAt(index, target)
    }
}
