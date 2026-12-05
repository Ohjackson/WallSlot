<p align="center">
  <img src="docs/icon.png" width="128" height="128" alt="WallSlot icon">
</p>

<h1 align="center">WallSlot</h1>

<p align="center">
  Nine wallpaper slots in your Mac's menu bar. Switch with a click or <kbd>⌃</kbd> <kbd>⌥</kbd> <kbd>1</kbd>–<kbd>9</kbd>, when the screen locks, or on a schedule.
</p>

<p align="center">
  <img alt="macOS 14+" src="https://img.shields.io/badge/macOS-14%2B-black?logo=apple">
  <img alt="Swift 6" src="https://img.shields.io/badge/Swift-6-F05138?logo=swift&logoColor=white">
  <img alt="No dependencies" src="https://img.shields.io/badge/dependencies-none-brightgreen">
  <img alt="License: MIT" src="https://img.shields.io/badge/license-MIT-blue">
</p>

## Why

Changing the wallpaper on a Mac means opening System Settings, finding the picture again and clicking through it, every time. WallSlot keeps up to nine pictures one click or one shortcut away: a calm one for focus, a bright one for the afternoon, a plain one for screen sharing. It can also switch for you when the screen locks or at the times you pick. No Dock icon, no accounts, no network.

## Features

- **Nine slots.** Each slot holds one picture (PNG, JPEG or HEIC) and an optional name. WallSlot keeps its own copy of the picture, so moving or deleting the original doesn't break the slot.
- **One click or one shortcut.** The menu lists your filled slots with a thumbnail; the current one has a checkmark. <kbd>⌃</kbd> <kbd>⌥</kbd> <kbd>1</kbd> … <kbd>⌃</kbd> <kbd>⌥</kbd> <kbd>9</kbd> apply slot 1…9 from any app. The shortcuts need no Accessibility permission and can be turned off.
- **Every display.** A slot is applied to all connected displays, and a display you connect later gets the current slot too.
- **Lock and unlock.** On lock, apply a slot of your choice (or do nothing). On unlock, bring back the wallpaper from before the lock, apply a slot, or follow the schedule.
- **Schedule.**
  - *Time rules:* a list like `08:00 → 1`, `18:00 → 3`, optionally only on some weekdays.
  - *Rotation:* every 5 to 720 minutes, go through a set of slots in order or shuffled.

  A manual change pauses the schedule until its next step, and the menu has a **Pause schedule** toggle. The schedule doesn't poll: it sets one timer for the next change and checks again after wake, unlock, and clock or time zone changes.
- **Stays out of the way.** Lives in the menu bar and can show the current slot number next to its icon.
- **Tiny.** One Swift package with AppKit and SwiftUI and nothing else.

Weather-based switching is planned for a later version; it isn't in 1.0.

## Install

Requires macOS 14 or later, on Apple silicon or Intel.

### Download

1. Download `WallSlot-<version>.dmg` from the Releases page of this repository.
2. Open it and drag **WallSlot** onto **Applications**.
3. WallSlot isn't notarized by Apple yet, so the first launch is blocked. Open it once, then go to **System Settings → Privacy & Security** and click **Open Anyway**. You only need to do this once.

Look for the picture-frame icon in the menu bar.

### Build from source

You need the Xcode Command Line Tools (`xcode-select --install`). From a copy of this repository:

```bash
./scripts/build-app.sh             # builds build.noindex/WallSlot.app
./scripts/build-app.sh --install   # or: builds, installs to /Applications and launches it
./scripts/make-dmg.sh              # or: builds build.noindex/WallSlot-<version>.dmg
```

`build-app.sh` signs the app with your first Apple Development certificate if you have one (set `WALLSLOT_SIGN_IDENTITY` to pick another), or ad hoc otherwise. A stable signature keeps **Launch at login** working across updates.

To start WallSlot at login, open **Settings → General** and turn on **Launch at login**.

## Usage

1. Click the menu bar icon and choose **Settings…**.
2. In **Slots**, pick a picture for each slot you want and give it a name if you like.
3. Click a slot in the menu, or press its shortcut.

| Shortcut | Action |
| --- | --- |
| <kbd>⌃</kbd> <kbd>⌥</kbd> <kbd>1</kbd> … <kbd>⌃</kbd> <kbd>⌥</kbd> <kbd>9</kbd> | Apply slot 1 … 9 (works everywhere) |
| <kbd>⌘</kbd> <kbd>,</kbd> | Settings (with the menu open) |
| <kbd>⌘</kbd> <kbd>Q</kbd> | Quit WallSlot (with the menu open) |

Settings has four tabs:

| Tab | What it sets |
| --- | --- |
| **Slots** | The picture and name of each slot |
| **Lock** | What happens when the screen locks and unlocks |
| **Schedule** | Off, time rules or rotation |
| **General** | Launch at login, shortcuts on or off, the slot number in the menu bar |

When several things want to change the wallpaper, the most direct one wins: a click or shortcut, then lock and unlock, then the schedule. While the screen is locked the schedule waits, and catches up when you unlock.

## Known limits

- **Current Space only.** macOS changes the wallpaper only on the current Space of each display; other Spaces keep theirs. This is a limit of the system API (`NSWorkspace.setDesktopImageURL`), not a setting.
- **Lock screen.** Whether a wallpaper set when the screen locks also shows on the lock screen is still being verified on macOS 27.

## Where your data lives

```
~/Library/Application Support/WallSlot/settings.json   settings
~/Library/Application Support/WallSlot/slots.json      slot names and the current slot
~/Library/Application Support/WallSlot/Slots/          copies of your pictures
```

## Development

```bash
swift build
swift test
```

| Path | Purpose |
| --- | --- |
| `Sources/WallSlot/App/` | App delegate, menu bar item, Settings window, General tab, menu bar icon |
| `Sources/WallSlot/Core/` | Slots, wallpaper service, settings storage, shared session state |
| `Sources/WallSlot/Features/Slots/` | Slot menu items, the Slots tab, global shortcuts |
| `Sources/WallSlot/Features/Lock/` | Lock and unlock watching and actions |
| `Sources/WallSlot/Features/Schedule/` | Time rules, rotation and the timer |
| `scripts/build-app.sh` | Builds the `.app` bundle; `--install` copies it to `/Applications` |
| `scripts/make-dmg.sh` | Builds a drag-to-install `.dmg` for releases |
| `scripts/make-icon.swift` | Regenerates `Resources/AppIcon.icns` and `docs/icon.png` |
| `docs/SPEC.md` | What the app does and how it's put together |

## License

[MIT](LICENSE) © Jaehyun Ahn
