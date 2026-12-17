import AppKit
import ExpenseCore

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var model: AppModel?
    private var statusItem: StatusItemController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.mainMenu = makeMainMenu()
        guard let (store, url) = openStore() else {
            NSApp.terminate(nil)
            return
        }
        let model = AppModel(store: store, dataFile: url)
        let statusItem = StatusItemController(model: model)
        self.model = model
        self.statusItem = statusItem

        // A menu bar app gives no sign of life when first opened, so show where it is.
        if !UserDefaults.standard.bool(forKey: "hasLaunched") {
            UserDefaults.standard.set(true, forKey: "hasLaunched")
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { statusItem.show() }
        }
    }

    /// Opening the app again, say from Spotlight, opens the popover.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        statusItem?.show()
        return false
    }

    /// Opens the expenses file, asking what to do for as long as it can't be
    /// opened. Returns nil if the answer is to quit.
    private func openStore() -> (ExpenseStore, URL)? {
        var (url, mustExist) = DataFile.atLaunch()
        while true {
            do {
                let store = try ExpenseStore(url: url, mustExist: mustExist)
                DataFile.remember(url)
                return (store, url)
            } catch {
                let alert = NSAlert()
                alert.alertStyle = .critical
                alert.messageText = "PaisaKhoi can’t open your expenses"
                alert.informativeText = "\(error.localizedDescription)\n\n\(url.path)"
                alert.addButton(withTitle: "Try Again")
                alert.addButton(withTitle: "Choose Another…")
                alert.addButton(withTitle: "Quit")
                NSApp.activate(ignoringOtherApps: true)
                switch alert.runModal() {
                case .alertFirstButtonReturn:
                    continue
                case .alertSecondButtonReturn:
                    let message = "Choose your expenses file, or a folder to start a new one in."
                    if let choice = DataFile.choose(message: message, current: url) {
                        (url, mustExist) = (choice, false)
                    }
                default:
                    return nil
                }
            }
        }
    }

    // MARK: Menu

    /// Never visible in a menu bar app, but text fields need its Edit menu for
    /// copy, paste and undo, and it hosts the popover's keyboard shortcuts.
    private func makeMainMenu() -> NSMenu {
        let appMenu = NSMenu()
        appMenu.addItem(withTitle: "Settings…", action: #selector(showSettings), keyEquivalent: ",")
        appMenu.addItem(withTitle: "Quit PaisaKhoi", action: #selector(NSApplication.terminate), keyEquivalent: "q")

        let editMenu = NSMenu(title: "Edit")
        editMenu.addItem(withTitle: "Undo", action: Selector(("undo:")), keyEquivalent: "z")
        editMenu.addItem(withTitle: "Redo", action: Selector(("redo:")), keyEquivalent: "Z")
        editMenu.addItem(withTitle: "Cut", action: #selector(NSText.cut), keyEquivalent: "x")
        editMenu.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        editMenu.addItem(withTitle: "Paste", action: #selector(NSText.paste), keyEquivalent: "v")
        editMenu.addItem(withTitle: "Select All", action: #selector(NSText.selectAll), keyEquivalent: "a")

        let viewMenu = NSMenu(title: "View")
        viewMenu.addItem(withTitle: "Add Expense", action: #selector(showAdd), keyEquivalent: "n")
        viewMenu.addItem(withTitle: "History", action: #selector(showHistory), keyEquivalent: "f")
        viewMenu.addItem(withTitle: "Dashboard", action: #selector(showDashboard), keyEquivalent: "d")

        let menu = NSMenu()
        for submenu in [appMenu, editMenu, viewMenu] {
            menu.addItem(withTitle: submenu.title, action: nil, keyEquivalent: "").submenu = submenu
        }
        return menu
    }

    @objc private func showAdd() { model?.open(.add) }
    @objc private func showHistory() { model?.open(.history) }
    @objc private func showDashboard() { model?.open(.dashboard) }
    @objc private func showSettings() { model?.open(.settings) }
}
