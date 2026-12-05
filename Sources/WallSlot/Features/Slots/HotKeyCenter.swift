import AppKit
import Carbon.HIToolbox

/// Global hotkeys ⌃⌥1…9 through Carbon `RegisterEventHotKey` (needs no Accessibility permission).
/// Registered while `settings.slots.hotkeysEnabled` is on.
@MainActor
final class HotKeyCenter {
    private static var shared: HotKeyCenter?

    private let store: SlotStore
    private let settings: SettingsStore
    private var handlerRef: EventHandlerRef?
    private var hotKeyRefs: [EventHotKeyRef] = []
    private var observation: ObservationToken?

    /// Called once at launch from `AppDelegate`.
    static func start(store: SlotStore, settings: SettingsStore, session: SessionState) {
        guard shared == nil else { return }
        let center = HotKeyCenter(store: store, settings: settings)
        shared = center
        center.observation = observeChanges { [weak center] in
            guard let center else { return }
            center.setRegistered(center.settings.settings.slots.hotkeysEnabled)
        }
    }

    private init(store: SlotStore, settings: SettingsStore) {
        self.store = store
        self.settings = settings
    }

    private var isRegistered: Bool { !hotKeyRefs.isEmpty }

    private func setRegistered(_ enabled: Bool) {
        if enabled, !isRegistered {
            register()
        } else if !enabled, isRegistered {
            unregister()
        }
    }

    private func register() {
        installHandlerIfNeeded()
        for slot in Slot.range {
            guard let keyCode = SlotHotKeys.keyCode(forSlot: slot),
                  let id = SlotHotKeys.hotKeyID(forSlot: slot) else { continue }
            var ref: EventHotKeyRef?
            let status = RegisterEventHotKey(
                keyCode, SlotHotKeys.carbonModifiers,
                EventHotKeyID(signature: SlotHotKeys.signature, id: id),
                GetApplicationEventTarget(), 0, &ref
            )
            if status == noErr, let ref {
                hotKeyRefs.append(ref)
            } else {
                NSLog("WallSlot: could not register hotkey \(SlotHotKeys.hint(forSlot: slot)) (status \(status))")
            }
        }
    }

    private func unregister() {
        for ref in hotKeyRefs {
            UnregisterEventHotKey(ref)
        }
        hotKeyRefs.removeAll()
    }

    private func installHandlerIfNeeded() {
        guard handlerRef == nil else { return }
        var eventType = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let status = InstallEventHandler(GetApplicationEventTarget(), hotKeyEventHandler, 1, &eventType, nil, &handlerRef)
        if status != noErr {
            NSLog("WallSlot: could not install hotkey handler (status \(status))")
        }
    }

    fileprivate static func handle(_ hotKeyID: EventHotKeyID) {
        guard let center = shared,
              let slot = SlotHotKeys.slot(forHotKeyID: hotKeyID.id, signature: hotKeyID.signature)
        else { return }
        if !center.store.apply(slot, reason: .manual) {
            NSSound.beep()
        }
    }
}

/// Carbon calls this on the main thread for every hotkey press of this app.
private func hotKeyEventHandler(_ next: EventHandlerCallRef?, _ event: EventRef?, _ userData: UnsafeMutableRawPointer?) -> OSStatus {
    guard let event else { return OSStatus(eventNotHandledErr) }
    var hotKeyID = EventHotKeyID()
    let status = GetEventParameter(
        event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
        nil, MemoryLayout<EventHotKeyID>.size, nil, &hotKeyID
    )
    guard status == noErr else { return status }
    MainActor.assumeIsolated {
        HotKeyCenter.handle(hotKeyID)
    }
    return noErr
}
