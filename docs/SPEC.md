# WallSlot — Spec

A menu bar app for macOS that switches the desktop wallpaper from up to nine saved slots: by click, when the screen locks or unlocks, and on a schedule.

- Platform: macOS 14+, Apple Silicon and Intel
- Language: Swift 6 (SwiftPM executable, no third-party dependencies)
- UI: AppKit `NSStatusItem` that opens a borderless `NSPanel` under the menu bar; SwiftUI (in `NSHostingController`) for the panel and the Settings window
- Languages: English (source text) and Korean; follows the system language unless one is picked in Settings → General
- No Dock icon (`LSUIElement`), not sandboxed, distributed as a signed `.app` / DMG from GitHub releases
- Bundle id: `dev.micheal.WallSlot`
- License: MIT

## Features

### 1. Slots (v1)
- Nine slots. Each slot holds one image (PNG, JPEG, HEIC), an optional name, and is either filled or empty.
- Choosing an image copies it into `~/Library/Application Support/WallSlot/Slots/`, so moving or deleting the original does not break the slot.
- A slot's picture comes from a file (open panel or drag and drop), from the Photos library (`PhotosPicker`; PNG, JPEG and HEIC are kept, other formats are converted to JPEG by `PhotoImport`), or from the wallpapers that ship with macOS (`SystemWallpapers`): the `.heic` pictures in `/System/Library/Desktop Pictures` and its `.wallpapers/<name>/` folders, and `Solid Colors/*.png`, in the order of `.orderedPictures.plist`, previewed from `.thumbnails/`. `.madesktop` entries are left out: they point to pictures macOS downloads on demand. Picking one names an unnamed slot after the wallpaper.
- The panel shows only the saved (filled) slots, three per row, as thumbnails with their number and name; clicking one applies it. The current slot is marked. Empty slots are filled in Settings.
- With no slot saved yet, the panel and the Slots tab offer **Save Current Wallpaper**: it copies the picture macOS reports for the main display into the first empty slot, names it after the file and makes it current, without changing the wallpaper. macOS 27 reports a stand-in (`/System/Library/CoreServices/DefaultDesktop.heic`, a link into `/System/Library/Wallpapers/`) for moving wallpapers, pictures from Photos and other non-file wallpapers; `CurrentWallpaper` refuses those and the app explains why instead of saving the wrong picture.
- No global hotkeys (removed after v1).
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
- A manual slot change, or a slot applied on lock / unlock, pauses the schedule until its next boundary. The panel has a "Pause schedule" switch.

### 4. Weather (later, beta)
Not in v1. Planned shape: a Beta toggle; weather from Open-Meteo (no API key) for a city the user types or the current location; map conditions (clear, cloudy, rain, snow, night) to slots; re-check every 30 minutes. WeatherKit is avoided because it needs a paid developer entitlement, which open-source builds can't share.

### Trigger priority
Manual (click) > lock / unlock > schedule.

## Known limits
- macOS applies a wallpaper change only to the **current Space** of each display. Other Spaces keep their wallpaper. This is a platform limit (`NSWorkspace.setDesktopImageURL`), shown as a note in Settings.
- Whether a wallpaper set at lock time appears on the lock screen is to be verified on macOS 27 (see Findings).

## Architecture

```
Package.swift
Sources/WallSlot/
  App/                  main.swift, AppDelegate.swift, StatusPanel.swift, StatusPanelView.swift,
                        PanelComponents.swift, SettingsWindow.swift, GeneralSettingsView.swift, MenuBarIcon.swift
  Core/                 Slot.swift, SlotStore.swift, WallpaperService.swift, AppSettings.swift,
                        SettingsStore.swift, SessionState.swift, Observe.swift, Localization.swift
  Features/
    Slots/              SlotsPanelSection.swift, SlotsSettingsView.swift, SlotsLogic.swift, SlotsSettings.swift,
                        SystemWallpapers.swift, SystemWallpaperPicker.swift
    Lock/               LockPanelSection.swift, LockWatcher.swift, LockSettings.swift
    Schedule/           SchedulePanelSection.swift, ScheduleSettingsView.swift, ScheduleEngine.swift, ScheduleSettings.swift
Tests/WallSlotTests/
  App/  Core/  Slots/  Lock/  Schedule/
Resources/AppIcon.icns, en.lproj/, ko.lproj/
scripts/build-app.sh, make-icon.swift, make-dmg.sh
docs/SPEC.md, icon.png, screenshot.png
README.md, LICENSE, .gitignore
```

### Core contracts (owned by the foundation step; features do not edit `Core/` or `App/`)
- `Slot`: `index` (1…9), `name`, `imageFileName` (inside the Slots folder), `isFilled`, `displayName` ("Slot N" when the name is blank).
- `SlotStore` (`@MainActor @Observable`): the nine slots, `currentSlot`, `slot(_:)`, `imageURL(for:)`, `apply(_ index:, reason: ApplyReason) -> Bool`, `snapshot() -> WallpaperSnapshot` (tagged with the current slot), `restore(_ snapshot: WallpaperSnapshot)` (recorded as `.unlock`), `saveCurrentWallpaper()`, `setImage(_ url:, for index:)`, `clear(_ index:)`, `rename(_:to:)`. `ApplyReason` = `.manual`, `.lock`, `.unlock`, `.schedule`. The slot list and current slot are saved in `slots.json` next to `settings.json`; images are copied into `Slots/` under a new file name each time (macOS caches desktop pictures by URL).
- `WallpaperService` (protocol `WallpaperSetting`, faked in tests): `snapshot() -> WallpaperSnapshot` (current image URL per display), `set(_ url:)` on all displays, `restore(_:)`, `onScreensChanged` (SlotStore re-applies the current slot when a display is added).
- `SessionState` (`@MainActor @Observable`): `isLocked`, `lockedAt`, `lastManualChange: Date?`, `lastApply: AppliedChange?` (slot, reason, date), and `scheduledSlot: ((Date) -> Int?)?`. Lock writes `isLocked`; SlotStore writes `lastApply` / `lastManualChange` through `record(_:)`; Schedule reads them and sets `scheduledSlot`, which Lock calls for "follow the schedule". Every change of `isLocked` posts `SessionState.lockDidChange`.
- Unlock order: Lock runs its unlock action first, then sets `isLocked = false`. Schedule, on `lockDidChange` to unlocked, catches up only if Lock did not apply anything for this unlock (`lastApply` is not an `.unlock` after `lockedAt`) and a schedule boundary passed while locked.
- `AppSettings`: Codable root `{ slots: SlotsSettings, lock: LockSettings, schedule: ScheduleSettings, general: GeneralSettings }`, saved as JSON at `~/Library/Application Support/WallSlot/settings.json`. Every settings struct decodes missing keys with defaults (`KeyedDecodingContainer.value(_:default:)`), so adding a field never breaks an existing file. Each feature's struct lives in its feature folder and is owned by that feature. `SlotsSettings` is empty since hotkeys were removed; an old `hotkeysEnabled` key is ignored.
- `observeChanges { … }` (`Core/Observe.swift`) re-runs a closure when `@Observable` values it read change; `ActionMenuItem` (`App/StatusPanel.swift`) is a closure-based menu item for the right-click menu.
- Text: `L("English text")` / `L("format", args…)` (`Core/Localization.swift`) looks the English text up, in the language `AppLanguage.shared` holds (`general.language`: system, English or Korean; switching redraws open views because they read the observable bundle), in `Resources/<language>.lproj/Localizable.strings` through `Bundle.main`; `build-app.sh` copies the `.lproj` folders into the app and lists `en`, `ko` in `CFBundleLocalizations`. SwiftUI views never take a raw string literal (it would skip `L`); `LocalizationTests` checks that every key has a Korean entry and that the format specifiers match.
- Each feature exposes three things that `App/` already calls:
  - `XPanelSection(store:settings:)` (a SwiftUI section of the panel, built from `PanelSection` / `PanelRow`)
  - `XSettingsView(store:settings:)` (a SwiftUI tab)
  - a `start(store:settings:session:)` entry point called once from `AppDelegate` (`LockWatcher.start`, `ScheduleEngine.start`)

## Panel

A click on the menu bar icon opens a rounded, blurred panel under it (360 pt wide). It closes on Esc, a click outside, or when another app takes focus. A right-click on the icon shows a small menu: Settings… (⌘,) and Quit WallSlot (⌘Q).

```
[thumbnail]  Slot 3 · Mountain
             Time rules · today 18:00 → 1 · Lock switching on
─────────────
Slots
 [1] [2] [3]
 [4] [5] [6]      saved slots only; click to apply
 [7] [8] [9]
─────────────
Lock
 Change on lock and unlock      (i) (switch)
   When locking                     (picker)      ┐ only while
   When unlocking                   (picker)      ┘ the switch is on
─────────────
Schedule
 Change on a schedule               (switch)
 Rotation · today 18:30 → 4                       (next change, or "Off · …")
   [ Time rules | Rotation ]                      ┐
   Pause schedule                   (switch)      │ only while
   Edit Rotation…                                 ┘ the switch is on
─────────────
WallSlot 1.0              Open Settings · Quit WallSlot
```

The panel turns things on and off and picks between them; Settings is where pictures, time rules and the rotation list are made. Nothing is set in both places.

- Lock: the switch opens the two pickers. The note that a slot applied when locking may not show on the lock screen itself sits behind the (i) icon as a hover tooltip. If unlocking is set to "Follow schedule" while the schedule is off, a gray line says it does nothing.
- Schedule: the switch is `ScheduleSettings.isOn` (`mode != .off`). Turning it off saves the mode in `lastMode`, so turning it back on resumes the same one (time rules the first time). The segmented control sets `chosenMode`. "Edit Time Rules…" / "Edit Rotation…" opens Settings on the Schedule tab, at that editor.

Settings window tabs: Slots, Schedule (edit time rules or the rotation list; a footer says what is in use and that on/off lives in the panel), General (launch at login via `SMAppService`, slot number in the menu bar, language, about). There is no Lock tab. `SettingsWindow.show(tab:)` opens a given tab.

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

Result in the app: the panel's lock row has an (i) tooltip that a slot applied when locking always changes the desktop but may not show on the lock screen itself.

How to confirm (a person at the Mac):
1. Fill two slots with very different images (e.g. slot 1 red, slot 2 blue). Apply slot 1.
2. Settings → Lock: turn on "Change wallpaper on lock / unlock", When locking = slot 2, When unlocking = Restore previous wallpaper.
3. Lock with ⌃⌘Q and keep the display on. Look at the lock screen for ~5 s: red (old), blue (new), or red then blue?
4. Unlock. The desktop should be red again (restore).
5. Repeat with the display asleep: lock, wait until the display turns off, press a key. Note the colour shown.
6. Optional: with two displays; with "Show as screen saver" on in Wallpaper settings.
7. To see the timing, run in Terminal before locking: `log stream --style compact --predicate 'process == "WallpaperAgent" AND eventMessage CONTAINS "Presentation"'` and compare with the moment the image changes. Write the result here.
