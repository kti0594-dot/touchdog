import AppKit
import SwiftUI

@main
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        withExtendedLifetime(delegate) {
            app.run()
        }
    }

    private var touchBar: TouchBarController!
    private var statusItem: NSStatusItem?
    private var showMenuItem: NSMenuItem?
    private var settingsWindow: NSWindow?

    func applicationDidFinishLaunching(_ notification: Notification) {
        touchBar = TouchBarController()
        touchBar.setup()
        setupStatusItem()

        if !Accessibility.isTrusted {
            Accessibility.requestPrompt()
        }
        if Settings.shared.autoPresent {
            perform(#selector(presentAtLaunch), with: nil, afterDelay: 0.5)
        }
        Updater.shared.start()
    }

    @objc private func checkForUpdates() {
        Updater.shared.checkForUpdates(userInitiated: true)
    }

    func applicationWillTerminate(_ notification: Notification) {
        touchBar?.teardown()
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        openSettings()
        return false
    }

    @objc private func presentAtLaunch() {
        touchBar.present()
    }

    // MARK: 메뉴바

    private func setupStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = item.button {
            if let image = NSImage(systemSymbolName: "dock.rectangle", accessibilityDescription: "TouchDog") {
                image.isTemplate = true
                button.image = image
            } else {
                button.title = "TD"
            }
            button.toolTip = "TouchDog"
        }

        let menu = NSMenu()
        menu.delegate = self

        let show = NSMenuItem(title: "터치바에 표시", action: #selector(toggleTouchBar), keyEquivalent: "")
        show.target = self
        menu.addItem(show)
        showMenuItem = show

        let settings = NSMenuItem(title: "설정…", action: #selector(openSettings), keyEquivalent: ",")
        settings.target = self
        menu.addItem(settings)

        let update = NSMenuItem(title: "업데이트 확인…", action: #selector(checkForUpdates), keyEquivalent: "")
        update.target = self
        menu.addItem(update)

        menu.addItem(.separator())

        let quit = NSMenuItem(title: "TouchDog 종료", action: #selector(quit), keyEquivalent: "q")
        quit.target = self
        menu.addItem(quit)

        item.menu = menu
        statusItem = item
        item.isVisible = Settings.shared.showMenuBarIcon
        NotificationCenter.default.addObserver(self, selector: #selector(settingsChanged),
                                               name: Settings.didChange, object: nil)
    }

    @objc private func settingsChanged() {
        statusItem?.isVisible = Settings.shared.showMenuBarIcon
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        showMenuItem?.state = touchBar.isShown ? .on : .off
    }

    @objc private func toggleTouchBar() {
        touchBar.toggle()
    }

    @objc private func openSettings() {
        if settingsWindow == nil {
            let host = NSHostingController(rootView: SettingsView(settings: Settings.shared))
            let window = NSWindow(contentViewController: host)
            window.title = "TouchDog 설정"
            window.styleMask = [.titled, .closable, .miniaturizable]
            window.isReleasedWhenClosed = false
            window.center()
            settingsWindow = window
        }
        NSApp.activate(ignoringOtherApps: true)
        settingsWindow?.makeKeyAndOrderFront(nil)
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }
}
