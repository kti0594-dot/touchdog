import AppKit

extension NSUserInterfaceItemIdentifier {
    static let appTile = NSUserInterfaceItemIdentifier("TouchDock.appTile")
    static let separatorTile = NSUserInterfaceItemIdentifier("TouchDock.separatorTile")
}

/// 앱 아이콘 한 칸: 아이콘 + 실행 중 점 + 앞에 있는 앱 배경 하이라이트
final class AppTileView: NSScrubberItemView {
    private let iconView = NSImageView()
    private let dotView = NSView()

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        layer?.cornerRadius = 6
        iconView.imageScaling = .scaleProportionallyUpOrDown
        addSubview(iconView)
        dotView.wantsLayer = true
        dotView.layer?.backgroundColor = NSColor.white.withAlphaComponent(0.9).cgColor
        dotView.layer?.cornerRadius = 1.5
        addSubview(dotView)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layout() {
        super.layout()
        let size: CGFloat = 22
        iconView.frame = NSRect(x: (bounds.width - size) / 2, y: bounds.height - size - 2, width: size, height: size)
        dotView.frame = NSRect(x: (bounds.width - 3) / 2, y: 1.5, width: 3, height: 3)
    }

    func configure(icon: NSImage, running: Bool, active: Bool) {
        iconView.image = icon
        dotView.isHidden = !running
        layer?.backgroundColor = active ? NSColor.white.withAlphaComponent(0.22).cgColor : NSColor.clear.cgColor
        needsLayout = true
    }
}

final class SeparatorTileView: NSScrubberItemView {
    private let line = NSView()

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        line.wantsLayer = true
        line.layer?.backgroundColor = NSColor.white.withAlphaComponent(0.35).cgColor
        addSubview(line)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layout() {
        super.layout()
        let height: CGFloat = 18
        line.frame = NSRect(x: (bounds.width - 1) / 2, y: (bounds.height - height) / 2, width: 1, height: height)
    }
}

/// 가운데 앱 영역(가로 스크롤). 앱 실행·종료·전환 시 자동 갱신.
@MainActor
final class AppStripController: NSObject, NSScrubberDataSource, NSScrubberFlowLayoutDelegate {
    static let tileWidth: CGFloat = 40
    static let separatorWidth: CGFloat = 11
    static let spacing: CGFloat = 2

    let scrubber = NSScrubber()
    private var entries: [DockEntry] = []
    private var preferredWidth: NSLayoutConstraint!
    private var maxWidth: NSLayoutConstraint!
    private var timer: Timer?

    override init() {
        super.init()
        scrubber.dataSource = self
        scrubber.delegate = self
        scrubber.mode = .free
        scrubber.isContinuous = false
        scrubber.showsArrowButtons = false
        scrubber.selectionBackgroundStyle = nil
        scrubber.selectionOverlayStyle = nil
        scrubber.backgroundColor = .clear

        let layout = NSScrubberFlowLayout()
        layout.itemSpacing = Self.spacing
        layout.itemSize = NSSize(width: Self.tileWidth, height: 30)
        scrubber.scrubberLayout = layout

        scrubber.register(AppTileView.self, forItemIdentifier: .appTile)
        scrubber.register(SeparatorTileView.self, forItemIdentifier: .separatorTile)

        scrubber.translatesAutoresizingMaskIntoConstraints = false
        preferredWidth = scrubber.widthAnchor.constraint(equalToConstant: Self.tileWidth)
        preferredWidth.priority = NSLayoutConstraint.Priority(740)
        maxWidth = scrubber.widthAnchor.constraint(lessThanOrEqualToConstant: Self.tileWidth)
        NSLayoutConstraint.activate([
            preferredWidth,
            maxWidth,
            scrubber.widthAnchor.constraint(greaterThanOrEqualToConstant: Self.tileWidth),
        ])
        scrubber.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        scrubber.setContentHuggingPriority(.defaultLow, for: .horizontal)

        let wnc = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.didLaunchApplicationNotification,
                     NSWorkspace.didTerminateApplicationNotification,
                     NSWorkspace.didActivateApplicationNotification,
                     NSWorkspace.didHideApplicationNotification,
                     NSWorkspace.didUnhideApplicationNotification] {
            wnc.addObserver(self, selector: #selector(workspaceChanged(_:)), name: name, object: nil)
        }
        DistributedNotificationCenter.default().addObserver(
            self, selector: #selector(workspaceChanged(_:)),
            name: NSNotification.Name("com.apple.dock.prefchanged"), object: nil)
        // Dock 고정 앱 변경은 알림이 오지 않을 수 있어 주기적으로도 확인
        timer = Timer.scheduledTimer(timeInterval: 5, target: self, selector: #selector(timerFired),
                                     userInfo: nil, repeats: true)

        refresh(force: true)
    }

    func invalidate() {
        timer?.invalidate()
        timer = nil
        NSWorkspace.shared.notificationCenter.removeObserver(self)
        DistributedNotificationCenter.default().removeObserver(self)
        NSObject.cancelPreviousPerformRequests(withTarget: self)
    }

    func refresh(force: Bool = false) {
        let newEntries = AppCatalog.shared.buildEntries(Settings.shared)
        guard force || newEntries != entries else { return }
        entries = newEntries
        scrubber.reloadData()
        let width = max(Self.tileWidth, contentWidth)
        preferredWidth.constant = width
        maxWidth.constant = width
    }

    private var contentWidth: CGFloat {
        guard !entries.isEmpty else { return 0 }
        let items = entries.reduce(CGFloat(0)) { $0 + size(of: $1).width }
        return items + Self.spacing * CGFloat(entries.count - 1)
    }

    private func size(of entry: DockEntry) -> NSSize {
        switch entry {
        case .app: return NSSize(width: Self.tileWidth, height: 30)
        case .separator: return NSSize(width: Self.separatorWidth, height: 30)
        }
    }

    @objc private func workspaceChanged(_ note: Notification) {
        NSObject.cancelPreviousPerformRequests(withTarget: self, selector: #selector(refreshNow), object: nil)
        perform(#selector(refreshNow), with: nil, afterDelay: 0.1)
    }

    @objc private func refreshNow() { refresh() }
    @objc private func timerFired() { refresh() }
    @objc private func clearSelection() { scrubber.selectedIndex = -1 }

    // MARK: NSScrubberDataSource

    func numberOfItems(for scrubber: NSScrubber) -> Int {
        entries.count
    }

    func scrubber(_ scrubber: NSScrubber, viewForItemAt index: Int) -> NSScrubberItemView {
        switch entries[index] {
        case .separator:
            return scrubber.makeItem(withIdentifier: .separatorTile, owner: nil) ?? SeparatorTileView(frame: .zero)
        case .app(let app):
            let view = (scrubber.makeItem(withIdentifier: .appTile, owner: nil) as? AppTileView) ?? AppTileView(frame: .zero)
            view.configure(icon: AppCatalog.shared.icon(for: app), running: app.isRunning, active: app.isActive)
            return view
        }
    }

    // MARK: NSScrubberFlowLayoutDelegate

    nonisolated func scrubber(_ scrubber: NSScrubber, layout: NSScrubberFlowLayout, sizeForItemAt itemIndex: Int) -> NSSize {
        // 레이아웃 콜백은 항상 메인 스레드에서 온다
        MainActor.assumeIsolated {
            guard entries.indices.contains(itemIndex) else { return NSSize(width: Self.tileWidth, height: 30) }
            return size(of: entries[itemIndex])
        }
    }

    // MARK: NSScrubberDelegate

    func scrubber(_ scrubber: NSScrubber, didSelectItemAt selectedIndex: Int) {
        perform(#selector(clearSelection), with: nil, afterDelay: 0)
        guard entries.indices.contains(selectedIndex), case .app(let app) = entries[selectedIndex] else { return }
        AppCatalog.shared.open(app)
    }
}
