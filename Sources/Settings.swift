import Foundation
import Combine

@MainActor
final class Settings: ObservableObject {
    static let shared = Settings()
    static let didChange = Notification.Name("TouchDog.SettingsDidChange")

    private let defaults = UserDefaults.standard

    // 왼쪽
    @Published var showEsc: Bool = false { didSet { store(showEsc, "showEsc") } }
    // 가운데
    @Published var showPinnedApps: Bool = false { didSet { store(showPinnedApps, "showPinnedApps") } }
    @Published var showDock: Bool = false { didSet { store(showDock, "showDock") } }
    @Published var showRunningApps: Bool = false { didSet { store(showRunningApps, "showRunningApps") } }
    // 오른쪽
    @Published var showBrightness: Bool = false { didSet { store(showBrightness, "showBrightness") } }
    @Published var showVolume: Bool = false { didSet { store(showVolume, "showVolume") } }
    @Published var showMedia: Bool = false { didSet { store(showMedia, "showMedia") } }
    @Published var showScreenshot: Bool = false { didSet { store(showScreenshot, "showScreenshot") } }
    @Published var showMissionControl: Bool = false { didSet { store(showMissionControl, "showMissionControl") } }
    @Published var showLock: Bool = false { didSet { store(showLock, "showLock") } }
    @Published var showClock: Bool = false { didSet { store(showClock, "showClock") } }
    @Published var clock24Hour: Bool = false { didSet { store(clock24Hour, "clock24Hour") } }
    // 일반
    @Published var autoPresent: Bool = false { didSet { store(autoPresent, "autoPresent") } }
    @Published var hideControlStrip: Bool = false { didSet { store(hideControlStrip, "hideControlStrip") } }
    @Published var autoCheckUpdates: Bool = false { didSet { store(autoCheckUpdates, "autoCheckUpdates") } }
    @Published var showMenuBarIcon: Bool = false { didSet { store(showMenuBarIcon, "showMenuBarIcon") } }
    @Published var fnShowsFunctionKeys: Bool = false { didSet { store(fnShowsFunctionKeys, "fnShowsFunctionKeys") } }
    // 앱 영역 모양
    @Published var appIconSize: Double = 22 { didSet { store(appIconSize, "appIconSize") } }
    @Published var appTileWidth: Double = 40 { didSet { store(appTileWidth, "appTileWidth") } }
    // 고정 앱 (.app 경로)
    @Published var pinnedApps: [String] = [] { didSet { store(pinnedApps, "pinnedApps") } }

    private init() {
        Self.migrateFromTouchDock(defaults)
        defaults.register(defaults: [
            "showEsc": true,
            "showPinnedApps": true,
            "showDock": true,
            "showRunningApps": true,
            "showBrightness": true,
            "showVolume": true,
            "showMedia": true,
            "showScreenshot": false,
            "showMissionControl": false,
            "showLock": false,
            "showClock": true,
            "clock24Hour": true,
            "autoPresent": true,
            "hideControlStrip": true,
            "autoCheckUpdates": true,
            "showMenuBarIcon": true,
            "fnShowsFunctionKeys": true,
            "appIconSize": 22.0,
            "appTileWidth": 40.0,
            "pinnedApps": [String](),
        ])
        showEsc = defaults.bool(forKey: "showEsc")
        showPinnedApps = defaults.bool(forKey: "showPinnedApps")
        showDock = defaults.bool(forKey: "showDock")
        showRunningApps = defaults.bool(forKey: "showRunningApps")
        showBrightness = defaults.bool(forKey: "showBrightness")
        showVolume = defaults.bool(forKey: "showVolume")
        showMedia = defaults.bool(forKey: "showMedia")
        showScreenshot = defaults.bool(forKey: "showScreenshot")
        showMissionControl = defaults.bool(forKey: "showMissionControl")
        showLock = defaults.bool(forKey: "showLock")
        showClock = defaults.bool(forKey: "showClock")
        clock24Hour = defaults.bool(forKey: "clock24Hour")
        autoPresent = defaults.bool(forKey: "autoPresent")
        hideControlStrip = defaults.bool(forKey: "hideControlStrip")
        autoCheckUpdates = defaults.bool(forKey: "autoCheckUpdates")
        showMenuBarIcon = defaults.bool(forKey: "showMenuBarIcon")
        fnShowsFunctionKeys = defaults.bool(forKey: "fnShowsFunctionKeys")
        appIconSize = defaults.double(forKey: "appIconSize")
        appTileWidth = defaults.double(forKey: "appTileWidth")
        pinnedApps = defaults.stringArray(forKey: "pinnedApps") ?? []
    }

    var showsAppArea: Bool { showPinnedApps || showDock || showRunningApps }
    var showsUtilities: Bool { showScreenshot || showMissionControl || showLock }

    /// 터치바 항목 구성이 바뀌었는지 판단하는 값. 바뀌면 터치바를 다시 만든다.
    var layoutSignature: String {
        [showEsc, showsAppArea, showBrightness, showVolume, showMedia,
         showScreenshot, showMissionControl, showLock, showClock, hideControlStrip]
            .map { $0 ? "1" : "0" }
            .joined()
    }

    func importFromDock() {
        var list = pinnedApps
        for path in AppCatalog.shared.dockPersistentAppPaths() where !list.contains(path) {
            list.append(path)
        }
        pinnedApps = list
    }

    /// 이전 이름(TouchDock, com.touchdock.TouchDock)의 설정을 한 번만 가져온다.
    private static func migrateFromTouchDock(_ defaults: UserDefaults) {
        let flag = "migratedFromTouchDock"
        guard !defaults.bool(forKey: flag) else { return }
        defaults.set(true, forKey: flag)
        guard let old = defaults.persistentDomain(forName: "com.touchdock.TouchDock") else { return }
        let keys = ["showEsc", "showPinnedApps", "showDock", "showRunningApps", "showBrightness",
                    "showVolume", "showMedia", "showScreenshot", "showMissionControl", "showLock",
                    "showClock", "clock24Hour", "autoPresent", "hideControlStrip", "pinnedApps"]
        for key in keys where defaults.object(forKey: key) == nil {
            if let value = old[key] { defaults.set(value, forKey: key) }
        }
    }

    private func store(_ value: Any, _ key: String) {
        defaults.set(value, forKey: key)
        NotificationCenter.default.post(name: Settings.didChange, object: nil)
    }
}
