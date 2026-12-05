# WallSlot — Spec

A menu bar app for macOS that switches the desktop wallpaper from up to nine saved slots: by click or hotkey, when the screen locks or unlocks, and on a schedule.

- Platform: macOS 14+, Apple Silicon and Intel
- Language: Swift 6 (SwiftPM executable, no third-party dependencies)
- UI: AppKit `NSStatusItem` + `NSMenu` for the menu bar, SwiftUI (in `NSHostingController`) for the Settings window
- No Dock icon (`LSUIElement`), not sandboxed, distributed as a signed `.app` / DMG from GitHub releases
- Bundle id: `dev.micheal.WallSlot`
- License: MIT

## Features

### 1. Slots (v1)
- Nine slots. Each slot holds one image (PNG, JPEG, HEIC), an optional name, and is either filled or empty.
- Choosing an image copies it into `~/Library/Application Support/WallSlot/Slots/`, so moving or deleting the original does not break the slot.
- The menu lists filled slots as `1  Name` with a small thumbnail; clicking one applies it. The current slot has a checkmark.
- Global hotkeys: ⌃⌥1 … ⌃⌥9 apply slot 1…9 (Carbon `RegisterEventHotKey`, no Accessibility permission). Can be turned off in Settings.
- Applying sets the image on every connected display. When a display is connected later, the current slot is applied to it too.

### 2. Lock / unlock (v1)
- On lock: do nothing, or apply slot N.
- On unlock: do nothing, restore the wallpaper from before the lock, apply slot N, or follow the schedule (apply what the schedule says for now).
- Events: `com.apple.screenIsLocked` / `com.apple.screenIsUnlocked` distributed notifications; `NSWorkspace` session resign / become active (fast user switching) as a fallback. Sleep / wake is not used: sleeping does not always lock, and a lock after sleep still posts `screenIsLocked`.
- While locked, the schedule does not change the wallpaper; it catches up on unlock.

### 3. Schedule (v1)
- Mode is one of: Off, Time rules, Rotation.
- Time rules: a list of `HH:mm → slot N`, optionally limited to weekdays. The rule whose time is the latest one not after now is active.
- Rotation: every N minutes (5…720), go through a chosen set of slots in order or shuffled.
- One timer armed for the next boundary (no per-minute polling). Re-evaluated on launch, wake, unlock, system clock change and time zone change.
- A manual slot change, or a slot applied on lock / unlock, pauses the schedule until its next boundary. The menu has a "Pause schedule" toggle.

### 4. Weather (later, beta)
Not in v1. Planned shape: a Beta toggle; weather from Open-Meteo (no API key) for a city the user types or the current location; map conditions (clear, cloudy, rain, snow, night) to slots; re-check every 30 minutes. WeatherKit is avoided because it needs a paid developer entitlement, which open-source builds can't share.

### Trigger priority
Manual (click / hotkey) > lock / unlock > schedule.

## Known limits
- macOS applies a wallpaper change only to the **current Space** of each display. Other Spaces keep their wallpaper. This is a platform limit (`NSWorkspace.setDesktopImageURL`), shown as a note in Settings.
- Whether a wallpaper set at lock time appears on the lock screen is to be verified on macOS 27 (see Findings).

## Architecture

```
Package.swift
Sources/WallSlot/
  App/                  main.swift, AppDelegate.swift, StatusMenu.swift, SettingsWindow.swift,
                        GeneralSettingsView.swift, MenuBarIcon.swift
  Core/                 Slot.swift, SlotStore.swift, WallpaperService.swift, AppSettings.swift,
                        SettingsStore.swift, SessionState.swift, Observe.swift
  Features/
    Slots/              SlotsMenuSection.swift, SlotsSettingsView.swift, HotKeyCenter.swift, SlotsSettings.swift
    Lock/               LockMenuSection.swift, LockSettingsView.swift, LockWatcher.swift, LockSettings.swift
    Schedule/           ScheduleMenuSection.swift, ScheduleSettingsView.swift, ScheduleEngine.swift, ScheduleSettings.swift
Tests/WallSlotTests/
  Core/  Slots/  Lock/  Schedule/
Resources/AppIcon.icns
scripts/build-app.sh, make-icon.swift, make-dmg.sh
docs/SPEC.md, icon.png, screenshot.png
README.md, LICENSE, .gitignore
```

### Core contracts (owned by the foundation step; features do not edit `Core/` or `App/`)
- `Slot`: `index` (1…9), `name`, `imageFileName` (inside the Slots folder), `isFilled`, `displayName` ("Slot N" when the name is blank).
- `SlotStore` (`@MainActor @Observable`): the nine slots, `currentSlot`, `slot(_:)`, `imageURL(for:)`, `apply(_ index:, reason: ApplyReason) -> Bool`, `snapshot() -> WallpaperSnapshot` (tagged with the current slot), `restore(_ snapshot: WallpaperSnapshot)` (recorded as `.unlock`), `setImage(_ url:, for index:)`, `clear(_ index:)`, `rename(_:to:)`. `ApplyReason` = `.manual`, `.lock`, `.unlock`, `.schedule`. The slot list and current slot are saved in `slots.json` next to `settings.json`; images are copied into `Slots/` under a new file name each time (macOS caches desktop pictures by URL).
- `WallpaperService` (protocol `WallpaperSetting`, faked in tests): `snapshot() -> WallpaperSnapshot` (current image URL per display), `set(_ url:)` on all displays, `restore(_:)`, `onScreensChanged` (SlotStore re-applies the current slot when a display is added).
- `SessionState` (`@MainActor @Observable`): `isLocked`, `lockedAt`, `lastManualChange: Date?`, `lastApply: AppliedChange?` (slot, reason, date), and `scheduledSlot: ((Date) -> Int?)?`. Lock writes `isLocked`; SlotStore writes `lastApply` / `lastManualChange`; Schedule reads them and sets `scheduledSlot`, which Lock calls for "follow the schedule". Every change of `isLocked` posts `SessionState.lockDidChange`.
- Unlock order: Lock runs its unlock action first, then sets `isLocked = false`. Schedule, on `lockDidChange` to unlocked, catches up only if Lock did not apply anything for this unlock (`lastApply` is not an `.unlock` after `lockedAt`) and a schedule boundary passed while locked.
- `AppSettings`: Codable root `{ slots: SlotsSettings, lock: LockSettings, schedule: ScheduleSettings, general: GeneralSettings }`, saved as JSON at `~/Library/Application Support/WallSlot/settings.json`. Every settings struct decodes missing keys with defaults (`KeyedDecodingContainer.value(_:default:)`), so adding a field never breaks an existing file. Each feature's struct lives in its feature folder and is owned by that feature. `SlotsSettings.hotkeysEnabled` exists from the start because the General tab toggles it.
- `observeChanges { … }` (`Core/Observe.swift`) re-runs a closure when `@Observable` values it read change; `ActionMenuItem` (`App/StatusMenu.swift`) is a closure-based menu item for feature menu sections.
- Each feature exposes three things that `App/` already calls:
  - `XMenuSection.items(store:settings:) -> [NSMenuItem]`, rebuilt every time the menu opens
  - `XSettingsView(store:settings:)` (a SwiftUI tab)
  - a `start(store:settings:session:)` entry point called once from `AppDelegate` (`HotKeyCenter.start`, `LockWatcher.start`, `ScheduleEngine.start`)

## Menu

```
1  Mountain          ✓
2  Ocean
…
─────────────
Schedule: Time rules · next 18:00 → 3
Pause schedule
─────────────
Change on lock / unlock   (toggle)
─────────────
Settings…            ⌘,
Quit WallSlot        ⌘Q
```

Settings window tabs: Slots, Lock, Schedule, General (launch at login via `SMAppService`, hotkeys on/off, about).

## Icons
- Menu bar: a monochrome template image drawn in code (`MenuBarIcon.swift`), 18 pt: a rounded picture frame with a small mountain. Optional: show the current slot number next to it.
- App icon: `scripts/make-icon.swift` draws `Resources/AppIcon.icns` and `docs/icon.png`.

## Findings
_Filled in during development (e.g. lock-screen behavior on macOS 27)._

### Lock screen and a wallpaper set at lock time (macOS 27.2, checked 2026-12-05)

**Question:** if WallSlot calls `NSWorkspace.setDesktopImageURL` right after `com.apple.screenIsLocked`, does the new image show on the lock screen?

**Answer: not verified. Likely the desktop changes, but the lock screen may keep the image it already showed.** Nobody has looked at a locked screen yet; everything below is indirect.

Verified (read-only checks on macOS 27.2):
- The lock screen is drawn live by `WallpaperAgent`, not from a cached picture. The unified log for a lock shows `loginwindow` taking wallpaper assertions (`contentType: desktop`, for the display's current Space) and `WallpaperAgent` switching `Presentation mode 'default' -> 'locked'`. So the lock screen shows the **desktop wallpaper of the current Space**, the same thing `setDesktopImageURL` changes.
- Order of events in that log: shield window raised (`com.apple.shieldWindowRaised`) → wallpaper assertions taken → presentation mode `locked` → `com.apple.screenIsLocked` posted (about 0.6 s after the shield). The lock screen is already showing the old wallpaper by the time WallSlot hears about the lock.
- The old mechanism (a cached `lockscreen.png` under `/Library/Caches/Desktop Pictures/`) is no longer written.
- The wallpaper store (`~/Library/Application Support/com.apple.wallpaper/Store/Index.plist`) has entries for all displays and Spaces, per display and per Space, but no separate lock-screen entry. On unlock the log shows `com.apple.screenLockUIIsShown` / `screenLockUIIsHidden`, then `shieldWindowLowered`, then `com.apple.screenIsUnlocked`.

Not verified:
- Whether `WallpaperAgent` redraws the lock screen when the desktop picture changes while presentation mode is `locked`. If it does, the lock slot shows (possibly after a short swap from the old image); if not, it only shows after unlock.
- When the display is asleep at lock time (lid close, display sleep), the change may simply be visible on wake. Untested.
- Behaviour with several displays or several Spaces (`setDesktopImageURL` only changes the current Space, which is also the one the lock screen asserts).
- If "Show as screen saver" is on with an Aerial, the lock screen may show the Aerial instead of the picture.

Web sources (no first-party documentation of this): Apple forum and community threads say that since Sonoma the lock screen always mirrors the desktop wallpaper and cannot be set separately (developer.apple.com/forums/thread/755776; discussions.apple.com threads on Sonoma/Sequoia lock screen wallpaper). No source covers changing the wallpaper *after* the lock started. Apple DTS has said there is no API for wallpaper internals (developer.apple.com/forums/thread/761394).

Result in the app: the Lock tab carries a short note that a slot applied when locking always changes the desktop but may not show on the lock screen itself.

How to confirm (a person at the Mac):
1. Fill two slots with very different images (e.g. slot 1 red, slot 2 blue). Apply slot 1.
2. Settings → Lock: turn on "Change wallpaper on lock / unlock", When locking = slot 2, When unlocking = Restore previous wallpaper.
3. Lock with ⌃⌘Q and keep the display on. Look at the lock screen for ~5 s: red (old), blue (new), or red then blue?
4. Unlock. The desktop should be red again (restore).
5. Repeat with the display asleep: lock, wait until the display turns off, press a key. Note the colour shown.
6. Optional: with two displays; with "Show as screen saver" on in Wallpaper settings.
7. To see the timing, run in Terminal before locking: `log stream --style compact --predicate 'process == "WallpaperAgent" AND eventMessage CONTAINS "Presentation"'` and compare with the moment the image changes. Write the result here.
