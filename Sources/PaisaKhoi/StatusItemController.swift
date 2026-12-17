import AppKit
import SwiftUI

/// Owns the menu bar icon and the popover that hangs from it.
final class StatusItemController: NSObject, NSPopoverDelegate {
    private let model: AppModel
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let popover = NSPopover()
    private var previousApp: NSRunningApplication?

    init(model: AppModel) {
        self.model = model
        super.init()

        let image = NSImage(systemSymbolName: "wallet.bifold", accessibilityDescription: "PaisaKhoi")
            ?? NSImage(systemSymbolName: "creditcard", accessibilityDescription: "PaisaKhoi")
        image?.isTemplate = true
        statusItem.button?.image = image
        statusItem.button?.toolTip = "PaisaKhoi"
        statusItem.button?.target = self
        statusItem.button?.action = #selector(clicked)
        statusItem.button?.sendAction(on: [.leftMouseUp, .rightMouseUp])

        popover.behavior = .transient
        popover.animates = false
        popover.delegate = self

        // The popover is kept on screen based on its size when it opens. Left to
        // SwiftUI, the size arrives a moment later and pushes it off the edge.
        let content = NSHostingController(rootView: RootView(model: model))
        content.sizingOptions = []
        popover.contentViewController = content
        popover.contentSize = RootView.size

        model.closePopover = { [weak self] in self?.popover.performClose(nil) }
        model.togglePopover = { [weak self] in self?.toggle() }
        model.chooseDataFile = { [weak self] in self?.chooseDataFile() }
        model.confirmOwner = { [weak self] reason in
            guard let comeBack = self?.stepAside() else { return false }
            defer { comeBack() }
            return try await DeviceOwner.confirm(reason: reason)
        }
    }

    func show() {
        guard let button = statusItem.button, !popover.isShown, NSApp.modalWindow == nil else { return }
        let frontmost = NSWorkspace.shared.frontmostApplication
        previousApp = frontmost == .current ? nil : frontmost
        model.popoverWillOpen()
        // Otherwise it follows the menu bar, which can be dark in light mode.
        popover.appearance = NSApp.effectiveAppearance
        NSApp.activate(ignoringOtherApps: true)
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        popover.contentViewController?.view.window?.makeKey()
    }

    private func toggle() {
        if popover.isShown {
            popover.performClose(nil)
        } else {
            show()
        }
    }

    @objc private func clicked() {
        let event = NSApp.currentEvent
        if event?.type == .rightMouseUp || event?.modifierFlags.contains(.control) == true {
            showMenu()
        } else {
            toggle()
        }
    }

    private func showMenu() {
        popover.performClose(nil)
        let menu = NSMenu()
        menu.addItem(withTitle: "Add Expense…", action: #selector(openAdd), keyEquivalent: "").target = self
        menu.addItem(withTitle: "Settings…", action: #selector(openSettings), keyEquivalent: "").target = self
        menu.addItem(.separator())
        menu.addItem(withTitle: "Quit PaisaKhoi", action: #selector(NSApplication.terminate), keyEquivalent: "")
        // Attaching the menu only for this click keeps left click for the popover.
        statusItem.menu = menu
        statusItem.button?.performClick(nil)
        statusItem.menu = nil
    }

    @objc private func openAdd() {
        show()
    }

    @objc private func openSettings() {
        show()
        model.open(.settings)
    }

    /// The popover closes as soon as another window takes over, so close it
    /// before showing one. Call the result to open it again afterwards.
    private func stepAside() -> () -> Void {
        let returnTo = previousApp
        previousApp = nil // Stay active while the popover is closed.
        popover.performClose(nil)
        return { [self] in
            show()
            previousApp = returnTo
        }
    }

    private func chooseDataFile() {
        let comeBack = stepAside()
        let choice = DataFile.choose(
            message: "Choose a folder to move your expenses to, or an existing expenses file to switch to.",
            current: model.dataFile
        )
        comeBack()
        model.open(.settings)
        if let choice { model.useDataFile(choice) }
    }

    /// Hands the keyboard back to whatever the user was doing.
    func popoverDidClose(_ notification: Notification) {
        defer { previousApp = nil }
        guard NSApp.isActive, let previousApp, !previousApp.isTerminated else { return }
        NSApp.yieldActivation(to: previousApp)
        previousApp.activate()
    }
}
