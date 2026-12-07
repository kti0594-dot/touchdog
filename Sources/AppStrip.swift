import AppKit

extension NSUserInterfaceItemIdentifier {
    static let appTile = NSUserInterfaceItemIdentifier("TouchDog.appTile")
    static let separatorTile = NSUserInterfaceItemIdentifier("TouchDog.separatorTile")
}

/// 앱 아이콘 한 칸: 아이콘 + 실행 중 점 + 앞에 있는 앱 배경 하이라이트. 길게 누르면 onLongPress.
final class AppTileView: NSScrubberItemView {
    private let iconView = NSImageView()
    private let dotView = NSView()
    private var iconSize: CGFloat = 22
    var onLongPress: (() -> Void)?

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

        let press = NSPressGestureRecognizer(target: self, action: #selector(pressed(_:)))
        press.allowedTouchTypes = .direct
        press.minimumPressDuration = 0.5
        addGestureRecognizer(press)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    @objc private func pressed(_ recognizer: NSPressGestureRecognizer) {
        if recognizer.state == .began { onLongPress?() }
    }

    override func layout() {
        super.layout()
        let size = iconSize
        let y = max(0, min(bounds.height - size - 2, (bounds.height - size) / 2 + 2))
        iconView.frame = NSRect(x: (bounds.width - size) / 2, y: y, width: size, height: size)
        dotView.frame = NSRect(x: (bounds.width - 3) / 2, y: 1.5, width: 3, height: 3)
    }

    func configure(icon: NSImage, running: Bool, active: Bool, iconSize: CGFloat) {
        iconView.image = icon
        self.iconSize = iconSize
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
/// 아이콘을 길게 누르면 그 자리에 앱 동작 버튼(숨기기·종료·강제 종료 등)이 나타난다.
@MainActor
final class AppStripController: NSObject, NSScrubberDataSource, NSScrubberFlowLayoutDelegate {
    static let separatorWidth: CGFloat = 11
    static let spacing: CGFloat = 2
    static let minimumWidth: CGFloat = 40

    /// 터치바 항목에 넣는 뷰 (스크러버 + 길게 누르기 동작 버튼)
    let view = NSView()
    private let scrubber = NSScrubber()
    private let actionBar = NSStackView()

    private var entries: [DockEntry] = []
    private var preferredWidth: NSLayoutConstraint!
    private var maxWidth: NSLayoutConstraint!
    private var timer: Timer?
    private var actionEntry: AppEntry?
    private var suppressSelectionUntil = Date.distantPast

    private var tileWidth: CGFloat { CGFloat(Settings.shared.appTileWidth) }
    private var iconSize: CGFloat { CGFloat(Settings.shared.appIconSize) }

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
        layout.itemSize = NSSize(width: 40, height: 30)
        scrubber.scrubberLayout = layout

        scrubber.register(AppTileView.self, forItemIdentifier: .appTile)
        scrubber.register(SeparatorTileView.self, forItemIdentifier: .separatorTile)

        actionBar.orientation = .horizontal
        actionBar.spacing = 6
        actionBar.isHidden = true

        view.translatesAutoresizingMaskIntoConstraints = false
        scrubber.translatesAutoresizingMaskIntoConstraints = false
        actionBar.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scrubber)
        view.addSubview(actionBar)

        preferredWidth = view.widthAnchor.constraint(equalToConstant: Self.minimumWidth)
        preferredWidth.priority = NSLayoutConstraint.Priority(740)
        maxWidth = view.widthAnchor.constraint(lessThanOrEqualToConstant: Self.minimumWidth)
        NSLayoutConstraint.activate([
            preferredWidth,
            maxWidth,
            view.widthAnchor.constraint(greaterThanOrEqualToConstant: Self.minimumWidth),
            scrubber.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrubber.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrubber.topAnchor.constraint(equalTo: view.topAnchor),
            scrubber.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            actionBar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            actionBar.centerYAnchor.constraint(equalTo: view.centerYAnchor),
        ])
        view.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        view.setContentHuggingPriority(.defaultLow, for: .horizontal)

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
        updateWidth()
    }

    private func updateWidth() {
        var width = contentWidth
        if !actionBar.isHidden {
            width = max(width, actionBar.fittingSize.width)
        }
        width = max(Self.minimumWidth, width)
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
        case .app: return NSSize(width: tileWidth, height: 30)
        case .separator: return NSSize(width: Self.separatorWidth, height: 30)
        }
    }

    @objc private func workspaceChanged(_ note: Notification) {
        NSObject.cancelPreviousPerformRequests(withTarget: self, selector: #selector(refreshNow), object: nil)
        perform(#selector(refreshNow), with: nil, afterDelay: 0.1)
    }

    @objc private func refreshNow() {
        refresh()
        if actionEntry != nil { rebuildActionBar() }
    }

    @objc private func timerFired() { refresh() }
    @objc private func clearSelection() { scrubber.selectedIndex = -1 }

    // MARK: 길게 누르기 → 앱 동작

    private func showActions(for entry: AppEntry) {
        suppressSelectionUntil = Date().addingTimeInterval(1.0)
        actionEntry = entry
        rebuildActionBar()
        scrubber.isHidden = true
        actionBar.isHidden = false
        updateWidth()
        scheduleActionTimeout()
    }

    private func scheduleActionTimeout() {
        NSObject.cancelPreviousPerformRequests(withTarget: self, selector: #selector(hideActions), object: nil)
        perform(#selector(hideActions), with: nil, afterDelay: 6)
    }

    @objc private func hideActions() {
        NSObject.cancelPreviousPerformRequests(withTarget: self, selector: #selector(hideActions), object: nil)
        actionEntry = nil
        actionBar.isHidden = true
        scrubber.isHidden = false
        updateWidth()
    }

    private func runningApp(for entry: AppEntry) -> NSRunningApplication? {
        guard let pid = entry.pid else { return nil }
        let app = NSRunningApplication(processIdentifier: pid)
        return app?.isTerminated == false ? app : nil
    }

    private func rebuildActionBar() {
        guard let entry = actionEntry else { return }
        actionBar.arrangedSubviews.forEach { $0.removeFromSuperview() }

        let back = NSButton(image: NSImage(systemSymbolName: "chevron.left", accessibilityDescription: "뒤로") ?? NSImage(),
                            target: self, action: #selector(hideActions))
        back.translatesAutoresizingMaskIntoConstraints = false
        back.widthAnchor.constraint(equalToConstant: 36).isActive = true
        actionBar.addArrangedSubview(back)

        let icon = NSImageView(image: AppCatalog.shared.icon(for: entry))
        icon.translatesAutoresizingMaskIntoConstraints = false
        icon.widthAnchor.constraint(equalToConstant: 22).isActive = true
        icon.heightAnchor.constraint(equalToConstant: 22).isActive = true
        actionBar.addArrangedSubview(icon)

        let name = NSTextField(labelWithString: entry.name)
        name.textColor = .white
        name.font = .systemFont(ofSize: 13, weight: .medium)
        name.lineBreakMode = .byTruncatingTail
        name.widthAnchor.constraint(lessThanOrEqualToConstant: 160).isActive = true
        actionBar.addArrangedSubview(name)

        if let app = runningApp(for: entry) {
            if app.isHidden {
                actionBar.addArrangedSubview(actionButton("보이기", #selector(unhideApp)))
            } else {
                actionBar.addArrangedSubview(actionButton("숨기기", #selector(hideApp)))
            }
            actionBar.addArrangedSubview(actionButton("종료", #selector(quitApp)))
            let force = actionButton("강제 종료", #selector(forceQuitApp))
            force.bezelColor = .systemRed
            actionBar.addArrangedSubview(force)
        } else {
            actionBar.addArrangedSubview(actionButton("열기", #selector(openApp)))
        }
        if entry.url != nil {
            actionBar.addArrangedSubview(actionButton("Finder에서 보기", #selector(revealApp)))
        }
    }

    private func actionButton(_ title: String, _ action: Selector) -> NSButton {
        NSButton(title: title, target: self, action: action)
    }

    @objc private func hideApp() {
        if let entry = actionEntry { runningApp(for: entry)?.hide() }
        hideActions()
    }

    @objc private func unhideApp() {
        if let entry = actionEntry { runningApp(for: entry)?.unhide() }
        hideActions()
    }

    @objc private func quitApp() {
        if let entry = actionEntry { runningApp(for: entry)?.terminate() }
        hideActions()
    }

    @objc private func forceQuitApp() {
        if let entry = actionEntry { runningApp(for: entry)?.forceTerminate() }
        hideActions()
    }

    @objc private func openApp() {
        if let entry = actionEntry { AppCatalog.shared.open(entry) }
        hideActions()
    }

    @objc private func revealApp() {
        if let url = actionEntry?.url {
            NSWorkspace.shared.activateFileViewerSelecting([url])
        }
        hideActions()
    }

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
            view.configure(icon: AppCatalog.shared.icon(for: app), running: app.isRunning,
                           active: app.isActive, iconSize: iconSize)
            view.onLongPress = { [weak self] in self?.showActions(for: app) }
            return view
        }
    }

    // MARK: NSScrubberFlowLayoutDelegate

    nonisolated func scrubber(_ scrubber: NSScrubber, layout: NSScrubberFlowLayout, sizeForItemAt itemIndex: Int) -> NSSize {
        // 레이아웃 콜백은 항상 메인 스레드에서 온다
        MainActor.assumeIsolated {
            guard entries.indices.contains(itemIndex) else { return NSSize(width: tileWidth, height: 30) }
            return size(of: entries[itemIndex])
        }
    }

    // MARK: NSScrubberDelegate

    func scrubber(_ scrubber: NSScrubber, didSelectItemAt selectedIndex: Int) {
        perform(#selector(clearSelection), with: nil, afterDelay: 0)
        guard Date() >= suppressSelectionUntil else { return }
        guard entries.indices.contains(selectedIndex), case .app(let app) = entries[selectedIndex] else { return }
        AppCatalog.shared.open(app)
    }
}
