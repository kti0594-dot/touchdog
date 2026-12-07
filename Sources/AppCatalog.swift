import AppKit
import UniformTypeIdentifiers

struct AppEntry: Equatable {
    var key: String          // 번들 ID 또는 경로 (중복 제거용)
    var url: URL?
    var name: String
    var isRunning: Bool
    var isActive: Bool
    var pid: pid_t?
}

enum DockEntry: Equatable {
    case app(AppEntry)
    case separator
}

/// 고정 앱 / Dock / 실행 중 앱 목록 계산, 아이콘 캐시, 앱 실행.
@MainActor
final class AppCatalog {
    static let shared = AppCatalog()

    private var bundleIDCache: [String: String] = [:]
    private var iconCache: [String: NSImage] = [:]

    // MARK: Dock (com.apple.dock persistent-apps)

    func dockPersistentAppPaths() -> [String] {
        let domain = "com.apple.dock" as CFString
        CFPreferencesAppSynchronize(domain)
        guard let items = CFPreferencesCopyAppValue("persistent-apps" as CFString, domain) as? [[String: Any]] else {
            return []
        }
        var paths: [String] = []
        for item in items {
            guard let tile = item["tile-data"] as? [String: Any],
                  let file = tile["file-data"] as? [String: Any],
                  let string = file["_CFURLString"] as? String else { continue }
            if let url = URL(string: string), url.isFileURL {
                paths.append(url.standardizedFileURL.path)
            } else if string.hasPrefix("/") {
                paths.append(URL(fileURLWithPath: string).standardizedFileURL.path)
            }
        }
        return paths
    }

    // MARK: 목록 계산

    func buildEntries(_ settings: Settings) -> [DockEntry] {
        let workspace = NSWorkspace.shared
        let myPID = ProcessInfo.processInfo.processIdentifier
        let running = workspace.runningApplications.filter {
            $0.activationPolicy == .regular && $0.processIdentifier != myPID
        }
        let frontPID = workspace.frontmostApplication?.processIdentifier

        var byBundleID: [String: NSRunningApplication] = [:]
        var byPath: [String: NSRunningApplication] = [:]
        for app in running {
            if let bid = app.bundleIdentifier, byBundleID[bid] == nil { byBundleID[bid] = app }
            if let path = app.bundleURL?.standardizedFileURL.path { byPath[path] = app }
        }

        var seen = Set<String>()
        var claimed = Set<pid_t>()

        func makeEntry(path: String) -> AppEntry? {
            guard FileManager.default.fileExists(atPath: path) else { return nil }
            let bid = bundleID(forPath: path)
            let key = bid ?? path
            guard seen.insert(key).inserted else { return nil }
            var app: NSRunningApplication?
            if let bid { app = byBundleID[bid] }
            if app == nil { app = byPath[path] }
            if let app { claimed.insert(app.processIdentifier) }
            return AppEntry(
                key: key,
                url: app?.bundleURL ?? URL(fileURLWithPath: path),
                name: displayName(forPath: path),
                isRunning: app != nil,
                isActive: app != nil && app?.processIdentifier == frontPID,
                pid: app?.processIdentifier
            )
        }

        var pinned: [AppEntry] = []
        if settings.showPinnedApps {
            for path in settings.pinnedApps {
                if let e = makeEntry(path: path) { pinned.append(e) }
            }
        }

        var dock: [AppEntry] = []
        if settings.showDock {
            for path in dockPersistentAppPaths() {
                if let e = makeEntry(path: path) { dock.append(e) }
            }
        }

        var others: [AppEntry] = []
        if settings.showRunningApps {
            for app in running where !claimed.contains(app.processIdentifier) {
                let key = app.bundleIdentifier ?? app.bundleURL?.path ?? "pid:\(app.processIdentifier)"
                guard seen.insert(key).inserted else { continue }
                others.append(AppEntry(
                    key: key,
                    url: app.bundleURL,
                    name: app.localizedName ?? key,
                    isRunning: true,
                    isActive: app.processIdentifier == frontPID,
                    pid: app.processIdentifier
                ))
            }
        }

        var dockSection: [DockEntry] = dock.map { .app($0) }
        if !dock.isEmpty && !others.isEmpty { dockSection.append(.separator) }
        dockSection += others.map { .app($0) }

        var result: [DockEntry] = pinned.map { .app($0) }
        if !result.isEmpty && !dockSection.isEmpty { result.append(.separator) }
        result += dockSection
        return result
    }

    // MARK: 정보

    func bundleID(forPath path: String) -> String? {
        if let cached = bundleIDCache[path] { return cached.isEmpty ? nil : cached }
        let bid = Bundle(url: URL(fileURLWithPath: path))?.bundleIdentifier
        bundleIDCache[path] = bid ?? ""
        return bid
    }

    func displayName(forPath path: String) -> String {
        var name = FileManager.default.displayName(atPath: path)
        if name.hasSuffix(".app") { name = String(name.dropLast(4)) }
        return name
    }

    func icon(for entry: AppEntry) -> NSImage {
        if let cached = iconCache[entry.key] { return cached }
        var image: NSImage?
        if let url = entry.url, FileManager.default.fileExists(atPath: url.path) {
            image = NSWorkspace.shared.icon(forFile: url.path)
        }
        if image == nil, let pid = entry.pid {
            image = NSRunningApplication(processIdentifier: pid)?.icon
        }
        let result = image ?? NSWorkspace.shared.icon(for: .application)
        result.size = NSSize(width: 64, height: 64)
        iconCache[entry.key] = result
        return result
    }

    func icon(forPath path: String) -> NSImage {
        if let cached = iconCache[path] { return cached }
        let image = NSWorkspace.shared.icon(forFile: path)
        image.size = NSSize(width: 64, height: 64)
        iconCache[path] = image
        return image
    }

    // MARK: 실행 / 전환

    func open(_ entry: AppEntry) {
        if let url = entry.url {
            let config = NSWorkspace.OpenConfiguration()
            config.activates = true
            NSWorkspace.shared.openApplication(at: url, configuration: config)
        } else if let pid = entry.pid, let app = NSRunningApplication(processIdentifier: pid) {
            if app.isHidden { app.unhide() }
            app.activate(options: [.activateAllWindows])
        }
    }

    func openSystemApp(_ path: String) {
        let config = NSWorkspace.OpenConfiguration()
        config.activates = true
        NSWorkspace.shared.openApplication(at: URL(fileURLWithPath: path), configuration: config)
    }
}
