import AppKit
import ApplicationServices
import CoreGraphics

/// 키 이벤트 전송. 손쉬운 사용 권한이 있어야 동작한다.
@MainActor
enum SystemKeys {
    /// NX_KEYTYPE_* (IOKit/hidsystem/ev_keymap.h)
    enum Aux: Int32 {
        case soundUp = 0
        case soundDown = 1
        case brightnessUp = 2
        case brightnessDown = 3
        case mute = 7
        case play = 16
        case next = 17
        case previous = 18
    }

    static func pressEscape() {
        postKey(53)
    }

    static func postKey(_ code: CGKeyCode, flags: CGEventFlags = []) {
        let source = CGEventSource(stateID: .hidSystemState)
        for down in [true, false] {
            guard let event = CGEvent(keyboardEventSource: source, virtualKey: code, keyDown: down) else { continue }
            event.flags = flags
            event.post(tap: .cghidEventTap)
        }
    }

    /// NX 시스템 정의 이벤트(subtype 8)로 밝기·볼륨·미디어 키를 보낸다.
    static func press(_ key: Aux) {
        post(key, down: true)
        post(key, down: false)
    }

    private static func post(_ key: Aux, down: Bool) {
        let flags = NSEvent.ModifierFlags(rawValue: down ? 0xA00 : 0xB00)
        let state: Int32 = down ? 0xA : 0xB
        let data1 = Int((key.rawValue << 16) | (state << 8))
        let event = NSEvent.otherEvent(
            with: .systemDefined,
            location: .zero,
            modifierFlags: flags,
            timestamp: ProcessInfo.processInfo.systemUptime,
            windowNumber: 0,
            context: nil,
            subtype: 8,
            data1: data1,
            data2: -1
        )
        event?.cgEvent?.post(tap: .cghidEventTap)
    }
}

enum Accessibility {
    static var isTrusted: Bool { AXIsProcessTrusted() }

    static func requestPrompt() {
        let options = ["AXTrustedCheckOptionPrompt": true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)
    }

    static func openSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }
}
