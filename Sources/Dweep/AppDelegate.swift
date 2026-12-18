// Dweep · Copyright (c) 2026 Idievo Inc. · Built by Foyzul I.
// Released under the MIT License. See LICENSE in the project root.

import AppKit
import SwiftUI
import ServiceManagement

/// Borderless panel that floats over the notch. It can take keyboard focus
/// (for the quick note) without activating the app.
final class NotchPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect { frameRect }
}

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    let model = IslandModel()
    private var panel: NotchPanel!
    private var hoverTimer: Timer?
    private var hoverStart: Date?
    private var leaveStart: Date?
    private var previousApp: NSRunningApplication?

    private var statusItem: NSStatusItem!
    private var separator: NSStatusItem!

    func applicationDidFinishLaunching(_ notification: Notification) {
        makeStatusItems()
        makePanel()
        model.onHideIcons = { [weak self] hidden in self?.applyHide(hidden) }
        applyHide(model.iconsHidden)
        model.start()

        NotificationCenter.default.addObserver(
            self, selector: #selector(screensChanged),
            name: NSApplication.didChangeScreenParametersNotification, object: nil)

        hoverTimer = Timer.scheduledTimer(withTimeInterval: 1.0 / 30.0, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
    }

    // MARK: Screen + panel

    private var screen: NSScreen {
        NSScreen.screens.first { $0.safeAreaInsets.top > 0 } ?? NSScreen.main ?? NSScreen.screens[0]
    }

    private func notchSize(for s: NSScreen) -> CGSize {
        let top = s.safeAreaInsets.top
        if top > 0, let l = s.auxiliaryTopLeftArea, let r = s.auxiliaryTopRightArea {
            return CGSize(width: s.frame.width - l.width - r.width, height: top)
        }
        // Mac without a notch: draw a small island under the menu bar centre.
        let menuBar = s.frame.maxY - s.visibleFrame.maxY
        return CGSize(width: 180, height: max(menuBar, 24))
    }

    private func makePanel() {
        panel = NotchPanel(contentRect: .zero,
                           styleMask: [.borderless, .nonactivatingPanel],
                           backing: .buffered, defer: false)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.mainMenuWindow)) + 3)
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
        panel.isMovable = false
        panel.hidesOnDeactivate = false
        panel.ignoresMouseEvents = true
        panel.isReleasedWhenClosed = false

        let host = NSHostingView(rootView: IslandView(m: model))
        host.sizingOptions = []
        host.frame = NSRect(origin: .zero, size: IslandModel.canvas)
        panel.contentView = host
        layoutPanel()
        panel.orderFrontRegardless()
    }

    @objc private func screensChanged() { layoutPanel() }

    private func layoutPanel() {
        let s = screen
        model.notch = notchSize(for: s)
        let c = IslandModel.canvas
        panel.setFrame(NSRect(x: s.frame.midX - c.width / 2, y: s.frame.maxY - c.height,
                              width: c.width, height: c.height), display: true)
    }

    // MARK: Hover logic

    private func tick() {
        let p = NSEvent.mouseLocation
        let s = screen
        let n = model.notch
        let hot = NSRect(x: s.frame.midX - n.width / 2 - 14, y: s.frame.maxY - n.height - 6,
                         width: n.width + 28, height: n.height + 6)
        let o = model.openSize
        let area = NSRect(x: s.frame.midX - o.width / 2 - 10, y: s.frame.maxY - o.height - 14,
                          width: o.width + 20, height: o.height + 14)
        let dragging = NSEvent.pressedMouseButtons & 1 == 1

        if !model.isOpen {
            if hot.contains(p) {
                if hoverStart == nil { hoverStart = Date() }
                // Open quickly on hover, instantly when a file is dragged in.
                if dragging || Date().timeIntervalSince(hoverStart!) > 0.12 { setOpen(true) }
            } else {
                hoverStart = nil
            }
        } else {
            if area.contains(p) {
                leaveStart = nil
            } else {
                if leaveStart == nil { leaveStart = Date() }
                if Date().timeIntervalSince(leaveStart!) > 0.3 { setOpen(false) }
            }
        }
    }

    private func setOpen(_ open: Bool) {
        guard model.isOpen != open else { return }
        hoverStart = nil
        leaveStart = nil
        if open {
            previousApp = NSWorkspace.shared.frontmostApplication
        } else if panel.isKeyWindow {
            panel.makeFirstResponder(nil)
            previousApp?.activate()
        }
        model.setOpen(open)
        panel.ignoresMouseEvents = !open
    }

    // MARK: Menu bar

    private func makeStatusItems() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let b = statusItem.button {
            b.image = NSImage(systemSymbolName: "capsule.fill", accessibilityDescription: "Dweep")
            b.image?.isTemplate = true
        }
        let menu = NSMenu()
        menu.delegate = self
        statusItem.menu = menu

        // Icons the user ⌘-drags to the LEFT of this divider get hidden behind the notch.
        separator = NSStatusBar.system.statusItem(withLength: 14)
        if let b = separator.button {
            b.image = NSImage(systemSymbolName: "line.diagonal", accessibilityDescription: "Dweep divider")
            b.image?.isTemplate = true
            b.appearsDisabled = true
        }
    }

    private func applyHide(_ hidden: Bool) {
        separator?.length = hidden ? 10_000 : 14
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        let hide = NSMenuItem(title: "Hide menu bar icons", action: #selector(toggleHide), keyEquivalent: "")
        hide.state = model.iconsHidden ? .on : .off
        menu.addItem(hide)
        let hint = NSMenuItem(title: "⌘-drag icons left of the ⁄ divider to hide them", action: nil, keyEquivalent: "")
        hint.isEnabled = false
        menu.addItem(hint)
        menu.addItem(.separator())

        let glass = NSMenuItem(title: "Liquid Glass look", action: #selector(toggleGlass), keyEquivalent: "")
        glass.state = model.glass ? .on : .off
        menu.addItem(glass)
        menu.addItem(.separator())

        let hanafi = NSMenuItem(title: "Asr: Hanafi method", action: #selector(toggleHanafi), keyEquivalent: "")
        hanafi.state = model.prayer.hanafi ? .on : .off
        menu.addItem(hanafi)
        let login = NSMenuItem(title: "Open at login", action: #selector(toggleLogin), keyEquivalent: "")
        login.state = SMAppService.mainApp.status == .enabled ? .on : .off
        menu.addItem(login)
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "Clear clipboard history", action: #selector(clearClips), keyEquivalent: ""))
        menu.addItem(.separator())
        let ver = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "dev"
        menu.addItem(NSMenuItem(title: "About Dweep \(ver)", action: #selector(showAbout), keyEquivalent: ""))
        let credit = NSMenuItem(title: "Built by Foyzul I. · © Idievo Inc.", action: nil, keyEquivalent: "")
        credit.isEnabled = false
        menu.addItem(credit)
        menu.addItem(NSMenuItem(title: "Quit Dweep", action: #selector(quit), keyEquivalent: "q"))
        for item in menu.items where item.action != nil { item.target = self }
    }

    @objc private func toggleGlass() { model.glass.toggle() }
    @objc private func toggleHide() { model.iconsHidden.toggle() }
    @objc private func toggleHanafi() { model.prayer.hanafi.toggle() }
    @objc private func clearClips() { model.clipboard.clear() }
    @objc private func showAbout() {
        NSApp.activate(ignoringOtherApps: true)
        let credits = NSMutableAttributedString(
            string: "Your MacBook notch, as an island.\n\nBuilt by Foyzul I.\nCopyright © 2026 Idievo Inc.\nidievo.com · MIT License",
            attributes: [.font: NSFont.systemFont(ofSize: 11), .foregroundColor: NSColor.secondaryLabelColor])
        if let r = credits.string.range(of: "idievo.com") {
            credits.addAttribute(.link, value: URL(string: "https://idievo.com")!, range: NSRange(r, in: credits.string))
        }
        let para = NSMutableParagraphStyle()
        para.alignment = .center
        credits.addAttribute(.paragraphStyle, value: para, range: NSRange(location: 0, length: credits.length))
        NSApp.orderFrontStandardAboutPanel(options: [
            .applicationName: "Dweep",
            .credits: credits,
            NSApplication.AboutPanelOptionKey(rawValue: "Copyright"): "Copyright © 2026 Idievo Inc.",
        ])
    }

    @objc private func quit() { NSApp.terminate(nil) }

    @objc private func toggleLogin() {
        do {
            if SMAppService.mainApp.status == .enabled {
                try SMAppService.mainApp.unregister()
            } else {
                try SMAppService.mainApp.register()
            }
        } catch {
            NSSound.beep()
        }
    }
}
