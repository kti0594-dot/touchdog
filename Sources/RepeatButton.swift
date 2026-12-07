import AppKit

/// 길게 누르고 있으면 동작을 반복하는 터치바 버튼 (밝기·볼륨 연속 조절)
final class RepeatButton: NSButton {
    private var repeatTimer: Timer?
    private var didRepeat = false

    func enableRepeat() {
        let press = NSPressGestureRecognizer(target: self, action: #selector(pressed(_:)))
        press.allowedTouchTypes = .direct
        press.minimumPressDuration = 0.35
        press.allowableMovement = 20
        addGestureRecognizer(press)
    }

    @objc private func pressed(_ recognizer: NSPressGestureRecognizer) {
        switch recognizer.state {
        case .began:
            didRepeat = true
            fire()
            repeatTimer?.invalidate()
            repeatTimer = Timer.scheduledTimer(timeInterval: 0.09, target: self, selector: #selector(fire),
                                               userInfo: nil, repeats: true)
        case .ended, .cancelled, .failed:
            repeatTimer?.invalidate()
            repeatTimer = nil
            // 손 뗄 때 따라오는 클릭만 막고, 그 뒤 일반 탭은 다시 받는다
            perform(#selector(resetRepeat), with: nil, afterDelay: 0.3)
        default:
            break
        }
    }

    @objc private func resetRepeat() {
        didRepeat = false
    }

    @objc private func fire() {
        guard let action else { return }
        NSApp.sendAction(action, to: target, from: self)
    }

    /// 길게 눌러 반복한 뒤 손을 뗄 때 한 번 더 눌리는 것을 막는다.
    override func sendAction(_ action: Selector?, to target: Any?) -> Bool {
        if didRepeat && repeatTimer == nil {
            didRepeat = false
            return false
        }
        return super.sendAction(action, to: target)
    }
}
