import AppKit
import CryptoKit

/// 배포 저장소(공개)의 최신 Release 에 올라간 latest.json
struct UpdateManifest: Decodable {
    let version: String
    let pkgURL: URL
    let sha256: String
    let notes: String?
    let minimumSystemVersion: String?

    enum CodingKeys: String, CodingKey {
        case version
        case pkgURL = "pkg_url"
        case sha256
        case notes
        case minimumSystemVersion = "minimum_system_version"
    }
}

enum UpdateError: LocalizedError {
    case http(Int)
    case noRelease
    case badChecksum

    var errorDescription: String? {
        switch self {
        case .http(let code): return "서버 응답 오류 (HTTP \(code))"
        case .noRelease: return "아직 배포된 업데이트가 없습니다."
        case .badChecksum: return "내려받은 파일의 SHA-256이 맞지 않아 설치하지 않았습니다."
        }
    }
}

/// 자동 업데이트: 확인 → 알림 → 다운로드 → SHA-256 검증 → installer(관리자 암호) → 재실행(pkg postinstall)
@MainActor
final class Updater: NSObject, ObservableObject {
    static let shared = Updater()

    static let updatesRepository = "kti0594-dot/touchdog-updates"
    static let manifestURL = URL(string: "https://github.com/\(updatesRepository)/releases/latest/download/latest.json")!
    static let releasesPage = URL(string: "https://github.com/\(updatesRepository)/releases")!
    private static let checkInterval: TimeInterval = 24 * 60 * 60

    @Published private(set) var status = ""
    @Published private(set) var isBusy = false
    @Published private(set) var lastCheck: Date?

    private let defaults = UserDefaults.standard
    private var timer: Timer?

    var currentVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0"
    }

    override init() {
        super.init()
        lastCheck = defaults.object(forKey: "lastUpdateCheck") as? Date
    }

    func start() {
        timer = Timer.scheduledTimer(timeInterval: 60 * 60, target: self, selector: #selector(periodicCheck),
                                     userInfo: nil, repeats: true)
        perform(#selector(periodicCheck), with: nil, afterDelay: 15)
    }

    @objc private func periodicCheck() {
        guard Settings.shared.autoCheckUpdates, !isBusy else { return }
        if let lastCheck, Date().timeIntervalSince(lastCheck) < Self.checkInterval { return }
        checkForUpdates(userInitiated: false)
    }

    // MARK: 확인

    func checkForUpdates(userInitiated: Bool) {
        guard !isBusy else { return }
        isBusy = true
        status = "업데이트 확인 중…"
        Task { @MainActor in
            defer { self.isBusy = false }
            do {
                let manifest = try await self.fetchManifest()
                self.lastCheck = Date()
                self.defaults.set(self.lastCheck, forKey: "lastUpdateCheck")

                guard Self.compare(manifest.version, self.currentVersion) == .orderedDescending else {
                    self.status = "최신 버전입니다 (\(self.currentVersion))"
                    if userInitiated {
                        self.showMessage("최신 버전을 사용 중입니다", "TouchDog \(self.currentVersion)")
                    }
                    return
                }
                if let minimum = manifest.minimumSystemVersion, !Self.systemIsAtLeast(minimum) {
                    self.status = "새 버전 \(manifest.version)은 macOS \(minimum) 이상이 필요합니다"
                    if userInitiated { self.showMessage("업데이트를 설치할 수 없습니다", self.status) }
                    return
                }
                self.status = "새 버전 \(manifest.version)이 있습니다"
                if !userInitiated && self.defaults.string(forKey: "skippedVersion") == manifest.version {
                    return
                }
                self.promptInstall(manifest)
            } catch {
                self.status = "확인 실패: \(error.localizedDescription)"
                if userInitiated {
                    self.showMessage("업데이트를 확인하지 못했습니다", error.localizedDescription)
                }
            }
        }
    }

    private func fetchManifest() async throws -> UpdateManifest {
        let request = URLRequest(url: Self.manifestURL, cachePolicy: .reloadIgnoringLocalCacheData,
                                 timeoutInterval: 20)
        let (data, response) = try await URLSession.shared.data(for: request)
        let code = (response as? HTTPURLResponse)?.statusCode ?? 0
        if code == 404 { throw UpdateError.noRelease }
        guard code == 200 else { throw UpdateError.http(code) }
        return try JSONDecoder().decode(UpdateManifest.self, from: data)
    }

    private func promptInstall(_ manifest: UpdateManifest) {
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.messageText = "TouchDog \(manifest.version) 업데이트가 있습니다"
        var notes = (manifest.notes ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if notes.count > 1500 { notes = String(notes.prefix(1500)) + "…" }
        alert.informativeText = "현재 버전: \(currentVersion)\n\n\(notes)\n\n설치할 때 관리자 암호를 묻고, 끝나면 TouchDog이 다시 실행됩니다."
        alert.addButton(withTitle: "설치")
        alert.addButton(withTitle: "나중에")
        alert.addButton(withTitle: "이 버전 건너뛰기")
        switch alert.runModal() {
        case .alertFirstButtonReturn:
            install(manifest)
        case .alertThirdButtonReturn:
            defaults.set(manifest.version, forKey: "skippedVersion")
            status = "\(manifest.version) 건너뜀"
        default:
            break
        }
    }

    // MARK: 설치

    private func install(_ manifest: UpdateManifest) {
        Task { @MainActor in
            self.isBusy = true
            defer { self.isBusy = false }
            do {
                self.status = "\(manifest.version) 내려받는 중…"
                let (tempURL, response) = try await URLSession.shared.download(from: manifest.pkgURL)
                let code = (response as? HTTPURLResponse)?.statusCode ?? 0
                guard code == 200 else { throw UpdateError.http(code) }

                let fm = FileManager.default
                let dir = try fm.url(for: .cachesDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
                    .appendingPathComponent("com.touchdog.TouchDog/Updates", isDirectory: true)
                try fm.createDirectory(at: dir, withIntermediateDirectories: true)
                let pkg = dir.appendingPathComponent("TouchDog-\(manifest.version).pkg")
                try? fm.removeItem(at: pkg)
                try fm.moveItem(at: tempURL, to: pkg)

                self.status = "파일 검증 중…"
                let digest = SHA256.hash(data: try Data(contentsOf: pkg))
                    .map { String(format: "%02x", $0) }
                    .joined()
                guard digest == manifest.sha256.lowercased() else {
                    try? fm.removeItem(at: pkg)
                    throw UpdateError.badChecksum
                }

                self.status = "설치 중… (관리자 암호 입력)"
                try self.runInstaller(pkg)
            } catch {
                self.status = "업데이트 실패: \(error.localizedDescription)"
                self.showMessage("업데이트에 실패했습니다", error.localizedDescription)
            }
        }
    }

    /// osascript 로 관리자 권한 installer 실행. 별도 프로세스라 pkg preinstall 이 TouchDog 을 종료해도 계속 진행된다.
    private func runInstaller(_ pkg: URL) throws {
        let path = pkg.path
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
        let script = """
        do shell script "/usr/sbin/installer -pkg " & quoted form of "\(path)" & " -target /" \
        with prompt "TouchDog 업데이트를 설치하려면 암호가 필요합니다." with administrator privileges
        """

        let logURL = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Logs/TouchDog-update.log")
        FileManager.default.createFile(atPath: logURL.path, contents: nil)
        let log = try FileHandle(forWritingTo: logURL)

        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        process.arguments = ["-e", script]
        process.standardOutput = log
        process.standardError = log
        process.terminationHandler = { proc in
            let code = proc.terminationStatus
            Task { @MainActor in
                Updater.shared.installerFinished(code: code, logURL: logURL)
            }
        }
        try process.run()
    }

    private func installerFinished(code: Int32, logURL: URL) {
        // 성공하면 보통 pkg preinstall 이 이 프로세스를 종료하고 postinstall 이 새 버전을 실행한다.
        if code == 0 {
            status = "설치 완료"
            return
        }
        let log = (try? String(contentsOf: logURL, encoding: .utf8)) ?? ""
        if log.contains("-128") {
            status = "설치가 취소되었습니다"
            return
        }
        status = "설치 실패 (코드 \(code))"
        showMessage("업데이트 설치에 실패했습니다", log.isEmpty ? "installer 종료 코드 \(code)" : String(log.suffix(800)))
    }

    // MARK: helpers

    private func showMessage(_ title: String, _ text: String) {
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = text
        alert.addButton(withTitle: "확인")
        alert.runModal()
    }

    static func compare(_ a: String, _ b: String) -> ComparisonResult {
        func parts(_ s: String) -> [Int] {
            let trimmed = s.hasPrefix("v") ? String(s.dropFirst()) : s
            return trimmed.split(separator: ".").map { Int($0) ?? 0 }
        }
        let pa = parts(a), pb = parts(b)
        for i in 0..<max(pa.count, pb.count) {
            let x = i < pa.count ? pa[i] : 0
            let y = i < pb.count ? pb[i] : 0
            if x != y { return x < y ? .orderedAscending : .orderedDescending }
        }
        return .orderedSame
    }

    static func systemIsAtLeast(_ version: String) -> Bool {
        let p = version.split(separator: ".").map { Int($0) ?? 0 }
        let v = OperatingSystemVersion(majorVersion: p.count > 0 ? p[0] : 0,
                                       minorVersion: p.count > 1 ? p[1] : 0,
                                       patchVersion: p.count > 2 ? p[2] : 0)
        return ProcessInfo.processInfo.isOperatingSystemAtLeast(v)
    }
}
