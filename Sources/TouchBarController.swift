import AppKit

extension NSTouchBarItem.Identifier {
    static let tdEsc = NSTouchBarItem.Identifier("com.touchdog.TouchDog.esc")
    static let tdApps = NSTouchBarItem.Identifier("com.touchdog.TouchDog.apps")
    static let tdBrightness = NSTouchBarItem.Identifier("com.touchdog.TouchDog.brightness")
    static let tdVolume = NSTouchBarItem.Identifier("com.touchdog.TouchDog.volume")
    static let tdMedia = NSTouchBarItem.Identifier("com.touchdog.TouchDog.media")
    static let tdUtilities = NSTouchBarItem.Identifier("com.touchdog.TouchDog.utilities")
    static let tdClock = NSTouchBarItem.Identifier("com.touchdog.TouchDog.clock")
    static let tdTray = NSTouchBarItem.Identifier("com.touchdog.TouchDog.tray")
    static let tdFKeys = NSTouchBarItem.Identifier("com.touchdog.TouchDog.fkeys")
}

/// 시스템 전체 터치바(system modal)와 Control Strip 아이콘을 관리한다.
@MainActor
final class TouchBarController: NSObject, NSTouchBarDelegate {
    private let settings = Settings.shared
    private var bar: NSTouchBar?
    private var trayItem: NSCustomTouchBarItem?
    private var strip: AppStripController?
    private weak var clockLabel: NSTextField?
    private var clockTimer: Timer?
    private var signature = ""
    private(set) var wantsVisible = false
    private var fnBar: NSTouchBar?
    private var showingFunctionKeys = false
    private var flagsMonitors: [Any] = []

    private let clockFormatter = DateFormatter()

    override init() {
        super.init()
    }

    var isShown: Bool { wantsVisible }

    func setup() {
        let tray = NSCustomTouchBarItem(identifier: .tdTray)
        let image = NSImage(systemSymbolName: "dock.rectangle", accessibilityDescription: "TouchDog")
            ?? NSApp.applicationIconImage ?? NSImage()
        tray.view = NSButton(image: image, target: self, action: #selector(trayTapped))
        trayItem = tray
        SystemTouchBar.addSystemTrayItem(tray)
        SystemTouchBar.setControlStripPresence(.tdTray, true)

        NotificationCenter.default.addObserver(self, selector: #selector(settingsChanged),
                                               name: Settings.didChange, object: nil)
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(didWake),
                                                          name: NSWorkspace.didWakeNotification, object: nil)
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(didWake),
                                                          name: NSWorkspace.screensDidWakeNotification, object: nil)

        clockTimer = Timer.scheduledTimer(timeInterval: 1, target: self, selector: #selector(tickClock),
                                          userInfo: nil, repeats: true)
        signature = settings.layoutSignature

        // fn 키 감시 (다른 앱이 앞에 있을 때는 global, TouchDog 창이 앞일 때는 local)
        if let global = NSEvent.addGlobalMonitorForEvents(matching: .flagsChanged, handler: { [weak self] event in
            let down = event.modifierFlags.contains(.function)
            MainActor.assumeIsolated { self?.functionKeyChanged(down) }
        }) {
            flagsMonitors.append(global)
        }
        if let local = NSEvent.addLocalMonitorForEvents(matching: .flagsChanged, handler: { [weak self] event in
            let down = event.modifierFlags.contains(.function)
            MainActor.assumeIsolated { self?.functionKeyChanged(down) }
            return event
        }) {
            flagsMonitors.append(local)
        }
    }

    // MARK: fn → F1–F12

    private func functionKeyChanged(_ down: Bool) {
        if down {
            guard settings.fnShowsFunctionKeys, wantsVisible, !showingFunctionKeys else { return }
            showingFunctionKeys = true
            if fnBar == nil { fnBar = makeFunctionKeysBar() }
            if let fnBar {
                SystemTouchBar.present(fnBar, trayIdentifier: .tdTray, hideControlStrip: settings.hideControlStrip)
            }
        } else if showingFunctionKeys {
            showingFunctionKeys = false
            if let fnBar { SystemTouchBar.dismiss(fnBar) }
            if wantsVisible, let bar {
                SystemTouchBar.present(bar, trayIdentifier: .tdTray, hideControlStrip: settings.hideControlStrip)
            }
        }
    }

    private func makeFunctionKeysBar() -> NSTouchBar {
        let touchBar = NSTouchBar()
        touchBar.delegate = self
        var ids: [NSTouchBarItem.Identifier] = []
        if settings.showEsc { ids += [.tdEsc, .fixedSpaceSmall] }
        ids += [.flexibleSpace, .tdFKeys, .flexibleSpace]
        touchBar.defaultItemIdentifiers = ids
        return touchBar
    }

    private static let functionKeyCodes: [CGKeyCode] = [122, 120, 99, 118, 96, 97, 98, 100, 101, 109, 103, 111]

    @objc private func functionKeyTapped(_ sender: NSButton) {
        let index = sender.tag - 1
        guard Self.functionKeyCodes.indices.contains(index) else { return }
        SystemKeys.postKey(Self.functionKeyCodes[index], flags: .maskSecondaryFn)
    }

    func teardown() {
        flagsMonitors.forEach { NSEvent.removeMonitor($0) }
        flagsMonitors.removeAll()
        if let fnBar { SystemTouchBar.dismiss(fnBar) }
        if let bar { SystemTouchBar.dismiss(bar) }
        strip?.invalidate()
        if let trayItem {
            SystemTouchBar.setControlStripPresence(.tdTray, false)
            SystemTouchBar.removeSystemTrayItem(trayItem)
        }
    }

    // MARK: 표시 / 숨김

    func present() {
        if bar == nil { bar = makeBar() }
        guard let bar else { return }
        SystemTouchBar.setShowsCloseBoxWhenFrontMost(true)
        SystemTouchBar.present(bar, trayIdentifier: .tdTray, hideControlStrip: settings.hideControlStrip)
        SystemTouchBar.setControlStripPresence(.tdTray, true)
        wantsVisible = true
        strip?.refresh(force: true)
        tickClock()
    }

    func hide() {
        if showingFunctionKeys, let fnBar { SystemTouchBar.dismiss(fnBar) }
        showingFunctionKeys = false
        if let bar { SystemTouchBar.minimize(bar) }
        SystemTouchBar.setControlStripPresence(.tdTray, true)
        wantsVisible = false
    }

    func toggle() {
        isShown ? hide() : present()
    }

    private func rebuild() {
        let wasShown = wantsVisible
        if let old = bar { SystemTouchBar.dismiss(old) }
        strip?.invalidate()
        strip = nil
        bar = nil
        if let fnBar { SystemTouchBar.dismiss(fnBar) }
        fnBar = nil
        showingFunctionKeys = false
        if wasShown {
            present()
        } else {
            SystemTouchBar.setControlStripPresence(.tdTray, true)
        }
    }

    @objc private func trayTapped() {
        present()
    }

    @objc private func settingsChanged() {
        NSObject.cancelPreviousPerformRequests(withTarget: self, selector: #selector(applySettings), object: nil)
        perform(#selector(applySettings), with: nil, afterDelay: 0.15)
    }

    @objc private func applySettings() {
        let newSignature = settings.layoutSignature
        if newSignature != signature {
            signature = newSignature
            rebuild()
        } else {
            strip?.refresh(force: true)
            tickClock()
        }
    }

    @objc private func didWake() {
        perform(#selector(restoreAfterWake), with: nil, afterDelay: 1.5)
    }

    @objc private func restoreAfterWake() {
        SystemTouchBar.setControlStripPresence(.tdTray, true)
        if wantsVisible { present() }
    }

    // MARK: 터치바 구성

    private func makeBar() -> NSTouchBar {
        let touchBar = NSTouchBar()
        touchBar.delegate = self
        var ids: [NSTouchBarItem.Identifier] = []
        if settings.showEsc { ids += [.tdEsc, .fixedSpaceSmall] }
        if settings.showsAppArea { ids.append(.tdApps) }
        ids.append(.flexibleSpace)
        if settings.showBrightness { ids += [.tdBrightness, .fixedSpaceSmall] }
        if settings.showVolume { ids += [.tdVolume, .fixedSpaceSmall] }
        if settings.showMedia { ids += [.tdMedia, .fixedSpaceSmall] }
        if settings.showsUtilities { ids += [.tdUtilities, .fixedSpaceSmall] }
        if settings.showClock { ids.append(.tdClock) }
        if ids.last == .fixedSpaceSmall { ids.removeLast() }
        touchBar.defaultItemIdentifiers = ids
        signature = settings.layoutSignature
        return touchBar
    }

    func touchBar(_ touchBar: NSTouchBar, makeItemForIdentifier identifier: NSTouchBarItem.Identifier) -> NSTouchBarItem? {
        switch identifier {
        case .tdEsc:
            let item = NSCustomTouchBarItem(identifier: identifier)
            let button = NSButton(title: "esc", target: self, action: #selector(escTapped))
            button.translatesAutoresizingMaskIntoConstraints = false
            button.widthAnchor.constraint(equalToConstant: 64).isActive = true
            item.view = button
            item.customizationLabel = "Esc"
            return item

        case .tdApps:
            let controller = AppStripController()
            strip = controller
            let item = NSCustomTouchBarItem(identifier: identifier)
            item.view = controller.view
            item.visibilityPriority = .high
            item.customizationLabel = "앱"
            return item

        case .tdBrightness:
            return group(identifier, "밝기", [
                button("sun.min", "밝기 낮추기", #selector(brightnessDown), repeats: true),
                button("sun.max", "밝기 높이기", #selector(brightnessUp), repeats: true),
            ])

        case .tdVolume:
            return group(identifier, "볼륨", [
                button("speaker.slash.fill", "음소거", #selector(volumeMute)),
                button("speaker.wave.1.fill", "볼륨 낮추기", #selector(volumeDown), repeats: true),
                button("speaker.wave.3.fill", "볼륨 높이기", #selector(volumeUp), repeats: true),
            ])

        case .tdMedia:
            return group(identifier, "미디어", [
                button("backward.fill", "이전", #selector(mediaPrevious)),
                button("playpause.fill", "재생/정지", #selector(mediaPlayPause)),
                button("forward.fill", "다음", #selector(mediaNext)),
            ])

        case .tdUtilities:
            var buttons: [NSButton] = []
            if settings.showScreenshot { buttons.append(button("camera.viewfinder", "스크린샷", #selector(screenshot))) }
            if settings.showMissionControl { buttons.append(button("rectangle.3.group", "Mission Control", #selector(missionControl))) }
            if settings.showLock { buttons.append(button("lock.fill", "화면 잠금", #selector(lockScreen))) }
            return group(identifier, "도구", buttons)

        case .tdFKeys:
            var buttons: [NSButton] = []
            for number in 1...12 {
                let key = NSButton(title: "F\(number)", target: self, action: #selector(functionKeyTapped(_:)))
                key.tag = number
                key.translatesAutoresizingMaskIntoConstraints = false
                key.widthAnchor.constraint(equalToConstant: 64).isActive = true
                buttons.append(key)
            }
            return group(identifier, "F1–F12", buttons)

        case .tdClock:
            let item = NSCustomTouchBarItem(identifier: identifier)
            let label = NSTextField(labelWithString: "")
            label.font = NSFont.monospacedDigitSystemFont(ofSize: 15, weight: .regular)
            label.textColor = .white
            label.alignment = .center
            clockLabel = label
            item.view = label
            item.customizationLabel = "시계"
            tickClock()
            return item

        default:
            return nil
        }
    }

    private func button(_ symbol: String, _ label: String, _ action: Selector, repeats: Bool = false) -> NSButton {
        let result = RepeatButton()
        if let image = NSImage(systemSymbolName: symbol, accessibilityDescription: label) {
            result.image = image
            result.imagePosition = .imageOnly
        } else {
            result.title = label
        }
        result.bezelStyle = .rounded
        result.target = self
        result.action = action
        if repeats { result.enableRepeat() }
        result.translatesAutoresizingMaskIntoConstraints = false
        result.widthAnchor.constraint(equalToConstant: 40).isActive = true
        return result
    }

    private func group(_ identifier: NSTouchBarItem.Identifier, _ label: String, _ buttons: [NSButton]) -> NSTouchBarItem {
        let stack = NSStackView(views: buttons)
        stack.orientation = .horizontal
        stack.spacing = 2
        let item = NSCustomTouchBarItem(identifier: identifier)
        item.view = stack
        item.customizationLabel = label
        return item
    }

    @objc private func tickClock() {
        guard let clockLabel else { return }
        clockFormatter.locale = Locale.current
        clockFormatter.dateFormat = settings.clock24Hour ? "HH:mm" : "h:mm"
        let text = clockFormatter.string(from: Date())
        if clockLabel.stringValue != text { clockLabel.stringValue = text }
    }

    // MARK: 액션

    @objc private func escTapped() { SystemKeys.pressEscape() }
    @objc private func brightnessDown() { SystemKeys.press(.brightnessDown) }
    @objc private func brightnessUp() { SystemKeys.press(.brightnessUp) }
    @objc private func volumeMute() { SystemKeys.press(.mute) }
    @objc private func volumeDown() { SystemKeys.press(.soundDown) }
    @objc private func volumeUp() { SystemKeys.press(.soundUp) }
    @objc private func mediaPrevious() { SystemKeys.press(.previous) }
    @objc private func mediaPlayPause() { SystemKeys.press(.play) }
    @objc private func mediaNext() { SystemKeys.press(.next) }
    @objc private func screenshot() { AppCatalog.shared.openSystemApp("/System/Applications/Utilities/Screenshot.app") }
    @objc private func missionControl() { AppCatalog.shared.openSystemApp("/System/Applications/Mission Control.app") }
    @objc private func lockScreen() { SystemTouchBar.lockScreen() }
}
