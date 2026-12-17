import AppKit
import UniformTypeIdentifiers

/// Where the expenses file is, and how the user chooses another place for it.
enum DataFile {
    private static let name = "expenses.sqlite"
    private static let key = "dataFile"

    /// Points the app at another file during development, without remembering it.
    private static let override = ProcessInfo.processInfo.environment["PAISAKHOI_DB"]

    /// The file to open at launch. Once a file has been used it must exist:
    /// replacing a missing one with a blank would look like data loss.
    static func atLaunch() -> (url: URL, mustExist: Bool) {
        if let override { return (URL(filePath: override), false) }
        if let path = UserDefaults.standard.string(forKey: key) { return (URL(filePath: path), true) }
        return (URL.applicationSupportDirectory.appending(path: "PaisaKhoi/\(name)"), false)
    }

    static func remember(_ url: URL) {
        if override == nil { UserDefaults.standard.set(url.path, forKey: key) }
    }

    /// Asks for a folder to keep `expenses.sqlite` in, or for an existing file.
    static func choose(message: String, current: URL) -> URL? {
        let panel = NSOpenPanel()
        panel.message = message
        panel.prompt = "Choose"
        panel.canChooseFiles = true
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        panel.allowedContentTypes = ["sqlite", "sqlite3", "db"].compactMap { UTType(filenameExtension: $0) }
        panel.directoryURL = current.deletingLastPathComponent()
        NSApp.activate(ignoringOtherApps: true)
        guard panel.runModal() == .OK, let picked = panel.url else { return nil }

        let isFolder = (try? picked.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true
        guard isFolder else { return picked }

        let file = picked.appending(path: name)
        guard FileManager.default.fileExists(atPath: file.path), !isSame(file, current) else { return file }

        // They picked a folder, so they may not know what is already in it.
        let alert = NSAlert()
        alert.messageText = "Switch to the expenses already in “\(picked.lastPathComponent)”?"
        alert.informativeText = "That folder has its own \(name). PaisaKhoi will use it and leave your current file where it is. The two aren’t combined."
        alert.addButton(withTitle: "Switch")
        alert.addButton(withTitle: "Cancel")
        return alert.runModal() == .alertFirstButtonReturn ? file : nil
    }

    static func isSame(_ a: URL, _ b: URL) -> Bool {
        a.resolvingSymlinksInPath().path == b.resolvingSymlinksInPath().path
    }
}
