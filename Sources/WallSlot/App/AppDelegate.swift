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

    private var statusPanel: StatusPanelController?
    private lazy var settingsWindow = SettingsWindow(store: store, settings: settings)

    private var languageObservation: ObservationToken?

    func applicationDidFinishLaunching(_ notification: Notification) {
        // First, so everything below is built in the chosen language.
        languageObservation = observeChanges { [weak self] in
            guard let self else { return }
            AppLanguage.shared.set(self.settings.settings.general.language)
        }
        statusPanel = StatusPanelController(
            store: store,
            settings: settings,
            openSettings: { [weak self] tab in self?.settingsWindow.show(tab: tab) },
            addPicture: { [weak self] source in self?.settingsWindow.addPicture(from: source) }
        )
        LockWatcher.start(store: store, settings: settings, session: session)
        // `--args -WallSlotShowPanel YES` opens the panel right away, for screenshots and checking the layout.
        if UserDefaults.standard.bool(forKey: "WallSlotShowPanel") {
            DispatchQueue.main.async { [weak self] in self?.statusPanel?.showPanel() }
        }
    }
}
