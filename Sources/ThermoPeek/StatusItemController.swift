import AppKit
import SwiftUI

/// Owns the menu bar item, the panel that drops from it and the right-click menu.
@MainActor
final class StatusItemController: NSObject {
    private let model: AppModel
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let popover = NSPopover()
    private var shown: MenuBarContent?
    private var appearanceObserver: NSKeyValueObservation?
    private var eventMonitors: [Any] = []
    private let menus = MenuTracker()

    init(model: AppModel) {
        self.model = model
        super.init()
        // `.transient` also closes the panel when it loses the keyboard, which happens by itself when macOS
        // does not let us become the active app, as on the first launch. See `watchForDismissal`.
        popover.behavior = .applicationDefined
        popover.animates = false
        popover.delegate = self

        guard let button = item.button else { return }
        button.target = self
        button.action = #selector(clicked)
        // Not on mouse down: on macOS 26 a panel opened that way closed at the first real click inside it.
        button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        appearanceObserver = button.observe(\.effectiveAppearance) { [weak self] _, _ in
            MainActor.assumeIsolated { self?.redraw() }
        }
    }

    /// Cheap to call after every sample: touches the menu bar only if something visible changed.
    func update() {
        let content = MenuBarContent(model: model, previous: shown)
        guard content != shown, let button = item.button else { return }
        let old = shown
        shown = content
        if old?.items != content.items || old?.glyph != content.glyph { button.image = MenuBarImage.make(content) }
        if old?.description != content.description {
            button.toolTip = content.description
            button.setAccessibilityLabel(content.description.replacingOccurrences(of: "\n", with: ". "))
        }
    }

    private func redraw() {
        if let shown { item.button?.image = MenuBarImage.make(shown) }
    }

    // MARK: Clicks

    @objc private func clicked() {
        let event = NSApp.currentEvent
        if event?.type == .rightMouseUp || event?.modifierFlags.contains(.control) == true {
            popover.close()
            showMenu()
        } else if popover.isShown {
            popover.close()
        } else {
            showPanel()
        }
    }

    private func showMenu() {
        let menu = NSMenu()
        let strings = model.strings
        menu.addItem(withTitle: "\(strings.settings)…", action: #selector(showSettings), keyEquivalent: ",").target = self
        menu.addItem(.separator())
        menu.addItem(withTitle: strings.quit, action: #selector(NSApplication.terminate), keyEquivalent: "q")
        // A menu set permanently would also swallow left clicks.
        item.menu = menu
        item.button?.performClick(nil)
        item.menu = nil
    }

    // MARK: Panel

    @objc private func showSettings() { showPanel(.settings) }

    func showPanel(_ page: AppModel.Page = .readings, attempts: Int = 5) {
        guard let button = item.button else { return }
        model.page = page
        guard !popover.isShown else { return }
        // Built on demand and dropped on close, so nothing renders while the panel is hidden.
        let host = NSHostingController(rootView: PanelView(model: model))
        host.sizingOptions = .preferredContentSize
        popover.contentViewController = host
        // The menu bar can be dark in light mode, and the panel would copy it.
        popover.appearance = NSApp.effectiveAppearance
        // Plain activate() is only a request, and macOS often leaves the other app in front: no Esc key then.
        NSApp.activate(ignoringOtherApps: true)
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        guard popover.isShown else {
            // AppKit silently refuses until the menu bar has placed our item, just after launch.
            popover.contentViewController = nil
            guard attempts > 1 else { return }
            return DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { [weak self] in
                self?.showPanel(page, attempts: attempts - 1)
            }
        }
        host.view.window?.makeKey()
        // After the current click, which would otherwise clear the highlight again.
        DispatchQueue.main.async { [popover] in button.highlight(popover.isShown) }
        watchForDismissal()
    }

    /// Call when the app becomes or stops being the active one. macOS reports that late, so the news may
    /// be about an earlier opening or closing: look at how things stand once they have settled.
    func focusChanged() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in
            guard let self else { return }
            if !popover.isShown {
                returnFocus()
            } else if !NSApp.isActive, panelWindow?.isKeyWindow != true, !menus.isOpen, isOutside(NSEvent.mouseLocation) {
                popover.close()
            }
        }
    }

    /// Gives the keyboard back to the app the user was working in.
    private func returnFocus() {
        if NSApp.isActive { NSApp.hide(nil) }
    }

    private var panelWindow: NSWindow? { popover.contentViewController?.view.window }

    /// False on the panel, and on our menu bar item, whose own click closes the panel.
    private func isOutside(_ point: NSPoint) -> Bool {
        ![panelWindow, item.button?.window].contains { $0?.frame.contains(point) == true }
    }

    /// A click anywhere else or Esc closes the panel. The monitor should only hear clicks meant for other apps,
    /// but a click on the panel must never close it, so look at where the click was as well.
    private func watchForDismissal() {
        let outside = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] event in
            let time = event.timestamp
            MainActor.assumeIsolated {
                guard let self, !self.menus.wasOpen(at: time), self.isOutside(NSEvent.mouseLocation) else { return }
                self.popover.close()
            }
        }
        let escape = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard event.keyCode == 53 else { return event }
            MainActor.assumeIsolated { self?.popover.close() }
            return nil
        }
        eventMonitors = [outside, escape].compactMap { $0 }
    }
}

extension StatusItemController: NSPopoverDelegate {
    func popoverDidClose(_ notification: Notification) {
        eventMonitors.forEach(NSEvent.removeMonitor)
        eventMonitors = []
        item.button?.highlight(false)
        popover.contentViewController = nil
        returnFocus()
    }
}
