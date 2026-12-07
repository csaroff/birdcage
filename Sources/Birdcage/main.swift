import AppKit
import BirdcageCore
import SwiftUI

/// Esc closes the Walk of Shame window the same way the red close button does.
final class GauntletWindow: NSWindow {
    override func keyDown(with event: NSEvent) {
        // 53 is Escape. Catch it here so the SwiftUI hosting view can't swallow it.
        if event.keyCode == 53 {
            close()
            return
        }
        super.keyDown(with: event)
    }

    override func cancelOperation(_ sender: Any?) {
        close()
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private var statusItem: NSStatusItem!
    private var popover: NSPopover!
    private var controller: AppController!
    private var gauntletWindow: NSWindow?
    private var globalClickMonitor: Any?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        setupMainMenu()

        controller = AppController()
        controller.onStatusAppearanceChanged = { [weak self] in
            self?.updateStatusButton()
        }
        controller.onOpenGauntletRequested = { [weak self] in
            self?.openGauntletWindow()
        }

        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = statusItem.button {
            button.action = #selector(togglePopover(_:))
            button.target = self
            button.imagePosition = .imageLeading
        }
        updateStatusButton()

        popover = NSPopover()
        popover.behavior = .transient
        popover.animates = true
        let hostingController = NSHostingController(
            rootView: MenuBarPopoverView(controller: controller)
        )
        hostingController.sizingOptions = [.preferredContentSize]
        popover.contentViewController = hostingController

        globalClickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            guard let self, self.popover.isShown else { return }
            self.popover.performClose(nil)
        }
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        // Refuse normal Quit / Cmd+Q while X is caged so you cannot sneak out by quitting the app.
        if controller.isBlocked {
            NSSound.beep()
            controller.statusBanner = StatusBanner(
                kind: .warning,
                text: "Quit? Nice try, coward. Unblock properly through the Walk of Shame."
            )
            return .terminateCancel
        }
        return .terminateNow
    }

    func applicationWillTerminate(_ notification: Notification) {
        if let monitor = globalClickMonitor {
            NSEvent.removeMonitor(monitor)
        }
    }

    private func setupMainMenu() {
        let mainMenu = NSMenu()
        let editMenuItem = NSMenuItem()
        let editMenu = NSMenu(title: "Edit")
        editMenu.addItem(withTitle: "Undo", action: Selector(("undo:")), keyEquivalent: "z")
        editMenu.addItem(withTitle: "Redo", action: Selector(("redo:")), keyEquivalent: "Z")
        editMenu.addItem(.separator())
        editMenu.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        editMenu.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        editMenu.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        editMenu.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        editMenuItem.submenu = editMenu
        mainMenu.addItem(editMenuItem)
        NSApp.mainMenu = mainMenu
    }

    private func updateStatusButton() {
        guard let button = statusItem?.button else { return }
        button.image = MenuBarIcon.image(isBlocked: controller.isBlocked)
        if !controller.isBlocked, let remaining = controller.relockRemainingSeconds, remaining > 0 {
            button.title = " " + DurationFormatter.countdown(remaining)
            button.toolTip = "Birdcage — temporary pass (\(DurationFormatter.countdown(remaining)) left)"
        } else {
            button.title = ""
            button.toolTip = controller.isBlocked
                ? "Birdcage — X / Twitter is CAGED"
                : "Birdcage — X / Twitter is unblocked"
        }
    }

    @objc private func togglePopover(_ sender: AnyObject?) {
        guard let button = statusItem.button else { return }
        if popover.isShown {
            popover.performClose(sender)
        } else {
            controller.refreshStatusFromDisk()
            updateStatusButton()
            if let hosting = popover.contentViewController {
                hosting.view.layoutSubtreeIfNeeded()
                let fitting = hosting.view.fittingSize
                if fitting.width > 0 && fitting.height > 0 {
                    popover.contentSize = fitting
                }
            }
            let edge: NSRectEdge = button.isFlipped ? .maxY : .minY
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: edge)
            popover.contentViewController?.view.window?.makeKey()
            NSApp.activate(ignoringOtherApps: true)
        }
    }

    private func openGauntletWindow() {
        popover.performClose(nil)

        if let existing = gauntletWindow {
            existing.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }

        controller.recordGauntletStarted()

        let window = GauntletWindow(
            contentRect: NSRect(x: 0, y: 0, width: 540, height: 470),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        window.title = "Birdcage — Walk of Shame"
        window.isReleasedWhenClosed = false
        window.level = .floating
        window.center()
        window.delegate = self

        let view = UnblockGauntletView(controller: controller) { [weak self] in
            self?.closeGauntletWindow()
        }
        let hosting = NSHostingController(rootView: view)
        hosting.sizingOptions = [.preferredContentSize]
        window.contentViewController = hosting
        // The gauntlet lists goals that vary in number, so let the window follow the content.
        let fitting = hosting.view.fittingSize
        if fitting.width > 0 && fitting.height > 0 {
            window.setContentSize(fitting)
        }

        gauntletWindow = window
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    private func closeGauntletWindow() {
        gauntletWindow?.close()
        gauntletWindow = nil
    }

    func windowWillClose(_ notification: Notification) {
        if let closed = notification.object as? NSWindow, closed == gauntletWindow {
            gauntletWindow = nil
        }
    }
}

MainActor.assumeIsolated {
    let app = NSApplication.shared
    let delegate = AppDelegate()
    app.delegate = delegate
    app.run()
}
