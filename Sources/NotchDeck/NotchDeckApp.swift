import AppKit
import SwiftUI

@main
struct NotchDeckApp {
    static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        app.run()
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let controller = NotchController()
    private var statusItem: NSStatusItem?

    func applicationDidFinishLaunching(_ notification: Notification) {
        setupMenuBar()
        controller.start()

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.30) { [weak self] in
            self?.controller.expand()
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        controller.stop()
    }

    private func setupMenuBar() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = item.button {
            let img = NSImage(systemSymbolName: "suit.spade.fill", accessibilityDescription: "Notch Casino")
            img?.isTemplate = true
            button.image = img
            button.toolTip = "Notch Casino — Hover the MacBook notch to play"
        }

        let menu = NSMenu()
        let openItem = NSMenuItem(title: "Toggle Notch Casino", action: #selector(toggleOpen), keyEquivalent: "o")
        openItem.target = self
        menu.addItem(openItem)

        let pinItem = NSMenuItem(title: "Pin Open", action: #selector(togglePin), keyEquivalent: "p")
        pinItem.target = self
        menu.addItem(pinItem)

        let sizeItem = NSMenuItem(title: "Reset Drawer Size", action: #selector(resetSize), keyEquivalent: "0")
        sizeItem.target = self
        menu.addItem(sizeItem)

        let muteItem = NSMenuItem(title: "Toggle Sound", action: #selector(toggleMute), keyEquivalent: "m")
        muteItem.target = self
        menu.addItem(muteItem)

        menu.addItem(NSMenuItem.separator())

        let resetItem = NSMenuItem(title: "Restart Hold'em Ladder", action: #selector(newRun), keyEquivalent: "r")
        resetItem.target = self
        menu.addItem(resetItem)

        let quitItem = NSMenuItem(title: "Quit Notch Casino", action: #selector(quitApp), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)

        item.menu = menu
        self.statusItem = item
    }

    @objc private func toggleOpen() {
        if controller.isExpanded {
            controller.collapse(force: true)
        } else {
            controller.expand()
        }
    }

    @objc private func togglePin() { controller.togglePin() }
    @objc private func resetSize() { controller.resetSize() }
    @objc private func toggleMute() { controller.toggleMute() }
    @objc private func newRun() {
        controller.poker.startMatch(rivalIdx: 0)
        controller.expand()
    }
    @objc private func quitApp() { NSApp.terminate(nil) }
}
