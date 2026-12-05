import AppKit

/// Holds a lock file in Application Support for the life of the process, so a second copy exits.
func acquireSingleInstanceLock() -> Bool {
    try? FileManager.default.createDirectory(at: AppPaths.supportDirectory, withIntermediateDirectories: true)
    let fd = open(AppPaths.supportDirectory.appendingPathComponent(".lock").path, O_RDWR | O_CREAT, 0o644)
    guard fd >= 0 else { return true }
    return flock(fd, LOCK_EX | LOCK_NB) == 0
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let session = SessionState()
    let settings = SettingsStore()
    let wallpaper = WallpaperService()
    private(set) lazy var store = SlotStore(wallpaper: wallpaper, session: session)

    private var statusMenu: StatusMenu?
    private lazy var settingsWindow = SettingsWindow(store: store, settings: settings)

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusMenu = StatusMenu(store: store, settings: settings) { [weak self] in
            self?.settingsWindow.show()
        }
        HotKeyCenter.start(store: store, settings: settings, session: session)
        LockWatcher.start(store: store, settings: settings, session: session)
        ScheduleEngine.start(store: store, settings: settings, session: session)
    }
}
