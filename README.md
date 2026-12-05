<p align="center">
  <img src="docs/icon.png" width="128" height="128" alt="WallSlot icon">
</p>

<h1 align="center">WallSlot</h1>

<p align="center">
  Nine wallpaper slots in your Mac's menu bar. Switch with a click, when the screen locks, or on a schedule.
</p>

<p align="center">
  <img alt="macOS 14+" src="https://img.shields.io/badge/macOS-14%2B-black?logo=apple">
  <img alt="Swift 6" src="https://img.shields.io/badge/Swift-6-F05138?logo=swift&logoColor=white">
  <img alt="No dependencies" src="https://img.shields.io/badge/dependencies-none-brightgreen">
  <img alt="License: MIT" src="https://img.shields.io/badge/license-MIT-blue">
</p>

## Why

Changing the wallpaper on a Mac means opening System Settings, finding the picture again and clicking through it, every time. WallSlot keeps up to nine pictures one click away: a calm one for focus, a bright one for the afternoon, a plain one for screen sharing. It can also switch for you when the screen locks or at the times you pick. No Dock icon, no accounts, no network.

## Features

- **Nine slots.** Each slot holds one picture (PNG, JPEG or HEIC) and an optional name. Pick your own file or one of the wallpapers that come with macOS (Sonoma, the Mac and iMac colors, solid colors). WallSlot keeps its own copy of the picture, so moving or deleting the original doesn't break the slot.
- **One panel.** Click the menu bar icon for a panel with the slot in use, your saved slots as thumbnails (click one to apply it), and the lock and schedule switches. Turn a switch on and it opens up to show its options: what to do on lock and unlock, or time rules versus rotation with the next change.
- **Every display.** A slot is applied to all connected displays, and a display you connect later gets the current slot too.
- **Lock and unlock.** On lock, apply a slot of your choice (or do nothing). On unlock, bring back the wallpaper from before the lock, apply a slot, or follow the schedule.
- **Schedule.**
  - *Time rules:* a list like `08:00 → 1`, `18:00 → 3`, optionally only on some weekdays.
  - *Rotation:* every 5 to 720 minutes, go through a set of slots in order or shuffled.

  A manual change pauses the schedule until its next step, and the panel has a **Pause schedule** switch. You write the rules and choose the rotation slots in **Settings → Schedule**; the panel's **Edit Time Rules…** / **Edit Rotation…** link opens it there. The schedule doesn't poll: it sets one timer for the next change and checks again after wake, unlock, and clock or time zone changes.
- **Stays out of the way.** Lives in the menu bar and can show the current slot number next to its icon.
- **English and Korean.** WallSlot follows your Mac's language, or the one you pick in **Settings → General**.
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

1. Click the menu bar icon. With no slots saved yet, **Save Current Wallpaper** puts the wallpaper you have now into slot 1. Then choose **Open Settings**.
2. In **Slots**, click **Choose…** under a slot and pick **From a File…**, **From Photos…** or **macOS Wallpapers…**. Give the slot a name if you like.
3. Click a slot in the panel to apply it.
4. To switch automatically, turn on **Change on lock and unlock** or **Change on a schedule** in the panel.

Right-click the menu bar icon for **Settings…** (<kbd>⌘</kbd> <kbd>,</kbd>) and **Quit WallSlot** (<kbd>⌘</kbd> <kbd>Q</kbd>). The panel closes on <kbd>Esc</kbd> or a click outside it.

Settings is where you make things; the panel is where you turn them on and off. It has three tabs:

| Tab | What it sets |
| --- | --- |
| **Slots** | The picture and name of each slot |
| **Schedule** | The time rules and the rotation list (on/off and which one runs are in the panel) |
| **General** | Launch at login, the slot number in the menu bar, the language |

When several things want to change the wallpaper, the most direct one wins: a click, then lock and unlock, then the schedule. While the screen is locked the schedule waits, and catches up when you unlock.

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
| `Sources/WallSlot/App/` | App delegate, menu bar item and panel, Settings window, General tab, menu bar icon |
| `Sources/WallSlot/Core/` | Slots, wallpaper service, settings storage, shared session state, localization |
| `Sources/WallSlot/Features/Slots/` | The slot grid in the panel, the Slots tab, the macOS wallpaper picker |
| `Sources/WallSlot/Features/Lock/` | Lock and unlock watching and actions, the lock rows in the panel |
| `Sources/WallSlot/Features/Schedule/` | Time rules, rotation and the timer |
| `Resources/<language>.lproj/` | Translations; English is the source text, `ko.lproj` holds Korean |
| `scripts/build-app.sh` | Builds the `.app` bundle; `--install` copies it to `/Applications` |
| `scripts/make-dmg.sh` | Builds a drag-to-install `.dmg` for releases |
| `scripts/make-icon.swift` | Regenerates `Resources/AppIcon.icns` and `docs/icon.png` |
| `docs/SPEC.md` | What the app does and how it's put together |

## License

[MIT](LICENSE) © Jaehyun Ahn
