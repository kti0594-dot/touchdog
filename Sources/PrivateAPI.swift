import AppKit
import ObjectiveC

/// 시스템 전체 터치바 점유에 필요한 비공개 API 래퍼.
/// 링크 오류를 피하려고 dlopen/dlsym 과 objc 런타임으로만 호출한다.
@MainActor
enum SystemTouchBar {
    private static let dfrHandle: UnsafeMutableRawPointer? =
        dlopen("/System/Library/PrivateFrameworks/DFRFoundation.framework/DFRFoundation", RTLD_NOW)

    private typealias PresenceFn = @convention(c) (CFString, Bool) -> Void
    private typealias CloseBoxFn = @convention(c) (Bool) -> Void

    // MARK: DFRFoundation

    static func setControlStripPresence(_ identifier: NSTouchBarItem.Identifier, _ present: Bool) {
        guard let h = dfrHandle, let sym = dlsym(h, "DFRElementSetControlStripPresenceForIdentifier") else {
            NSLog("TouchDock: DFRElementSetControlStripPresenceForIdentifier 없음")
            return
        }
        unsafeBitCast(sym, to: PresenceFn.self)(identifier.rawValue as CFString, present)
    }

    static func setShowsCloseBoxWhenFrontMost(_ value: Bool) {
        guard let h = dfrHandle, let sym = dlsym(h, "DFRSystemModalShowsCloseBoxWhenFrontMost") else { return }
        unsafeBitCast(sym, to: CloseBoxFn.self)(value)
    }

    // MARK: NSTouchBarItem (Control Strip)

    static func addSystemTrayItem(_ item: NSTouchBarItem) {
        _ = callClassMethod(NSTouchBarItem.self, ["addSystemTrayItem:"], item)
    }

    static func removeSystemTrayItem(_ item: NSTouchBarItem) {
        _ = callClassMethod(NSTouchBarItem.self, ["removeSystemTrayItem:"], item)
    }

    // MARK: NSTouchBar (system modal)

    @discardableResult
    static func present(_ bar: NSTouchBar, trayIdentifier: NSTouchBarItem.Identifier, hideControlStrip: Bool) -> Bool {
        let cls: AnyClass = NSTouchBar.self
        let tray = trayIdentifier.rawValue as NSString

        // macOS 10.14+: placement 1 = Control Strip 숨김(전체 너비), 0 = Control Strip 유지
        let placementSel = NSSelectorFromString("presentSystemModalTouchBar:placement:systemTrayItemIdentifier:")
        if let m = class_getClassMethod(cls, placementSel) {
            typealias F = @convention(c) (AnyObject, Selector, NSTouchBar, Int64, NSString) -> Void
            unsafeBitCast(method_getImplementation(m), to: F.self)(cls as AnyObject, placementSel, bar, hideControlStrip ? 1 : 0, tray)
            return true
        }
        for name in ["presentSystemModalTouchBar:systemTrayItemIdentifier:",
                     "presentSystemModalFunctionBar:systemTrayItemIdentifier:"] {
            let sel = NSSelectorFromString(name)
            if let m = class_getClassMethod(cls, sel) {
                typealias F = @convention(c) (AnyObject, Selector, NSTouchBar, NSString) -> Void
                unsafeBitCast(method_getImplementation(m), to: F.self)(cls as AnyObject, sel, bar, tray)
                return true
            }
        }
        NSLog("TouchDock: system modal touch bar API 를 찾을 수 없음")
        return false
    }

    static func dismiss(_ bar: NSTouchBar) {
        _ = callClassMethod(NSTouchBar.self, ["dismissSystemModalTouchBar:", "dismissSystemModalFunctionBar:"], bar)
    }

    /// 닫되 Control Strip 아이콘은 남겨 두기. 없으면 dismiss 로 대체.
    static func minimize(_ bar: NSTouchBar) {
        if !callClassMethod(NSTouchBar.self, ["minimizeSystemModalTouchBar:", "minimizeSystemModalFunctionBar:"], bar) {
            dismiss(bar)
        }
    }

    // MARK: 화면 잠금 (login.framework)

    static func lockScreen() {
        if let h = dlopen("/System/Library/PrivateFrameworks/login.framework/Versions/Current/login", RTLD_NOW),
           let sym = dlsym(h, "SACLockScreenImmediate") {
            typealias F = @convention(c) () -> Int32
            _ = unsafeBitCast(sym, to: F.self)()
            return
        }
        // 대체: ⌃⌘Q
        SystemKeys.postKey(12, flags: [.maskCommand, .maskControl])
    }

    // MARK: helpers

    private static func callClassMethod(_ cls: AnyClass, _ names: [String], _ arg: AnyObject) -> Bool {
        for name in names {
            let sel = NSSelectorFromString(name)
            if let m = class_getClassMethod(cls, sel) {
                typealias F = @convention(c) (AnyObject, Selector, AnyObject) -> Void
                unsafeBitCast(method_getImplementation(m), to: F.self)(cls as AnyObject, sel, arg)
                return true
            }
        }
        return false
    }
}
