<p align="center">
  <img src="docs/icon.png" width="128" height="128" alt="WallSlot icon">
</p>

<h1 align="center">WallSlot</h1>

<p align="center">
  Nine wallpaper slots in your Mac's menu bar. Switch with a click or when the screen locks.
</p>

<p align="center">
  <img alt="macOS 14+" src="https://img.shields.io/badge/macOS-14%2B-black?logo=apple">
  <img alt="Swift 6" src="https://img.shields.io/badge/Swift-6-F05138?logo=swift&logoColor=white">
  <img alt="No dependencies" src="https://img.shields.io/badge/dependencies-none-brightgreen">
  <img alt="License: MIT" src="https://img.shields.io/badge/license-MIT-blue">
</p>

## Why

Changing the wallpaper on a Mac means opening System Settings, finding the picture again and clicking through it, every time. WallSlot keeps up to nine pictures one click away: a calm one for focus, a bright one for the afternoon, a plain one for screen sharing. It can also switch for you when the screen locks. No Dock icon, no accounts, no network.

## Features

- **Nine slots.** Each slot holds one picture (PNG, JPEG or HEIC) and an optional name. Pick your own file or one of the wallpapers that come with macOS (Sonoma, the Mac and iMac colors, solid colors). WallSlot keeps its own copy of the picture, so moving or deleting the original doesn't break the slot.
- **One panel.** Click the menu bar icon for a panel with the slot in use, your saved slots as thumbnails (click one to apply it), an **Add Wallpaper** button, and the lock switch. Turn the switch on and it opens up to show what to do on lock and unlock.
- **Every display.** A slot is applied to all connected displays, and a display you connect later gets the current slot too.
- **Lock and unlock.** On lock, apply a slot of your choice (or do nothing). On unlock, bring back the wallpaper from before the lock, or apply a slot.
- **Stays out of the way.** Lives in the menu bar and can show the current slot number next to its icon.
- **English and Korean.** WallSlot follows your Mac's language, or the one you pick in **Settings → General**.
- **Tiny.** One Swift package with AppKit and SwiftUI and nothing else.

Weather-based switching is planned for a later version; it isn't in 1.0.

## Install

Requires macOS 14 or later, on Apple silicon or Intel.

### Download

1. Download `WallSlot-<version>.dmg` from [Releases](https://github.com/Ohjackson/WallSlot/releases).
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

1. Click the menu bar icon, then **Add Wallpaper**. Pick **Save Current Wallpaper** for the wallpaper you have now, or **From a File…**, **From Photos…** or **macOS Wallpapers…**. The picture goes into the first empty slot.
2. Click a slot in the panel to apply it.
3. To switch when the screen locks, turn on **Change on lock and unlock** in the panel.
4. To rename, replace or clear a slot, choose **Open Settings**.

Right-click the menu bar icon for **Settings…** (<kbd>⌘</kbd> <kbd>,</kbd>) and **Quit WallSlot** (<kbd>⌘</kbd> <kbd>Q</kbd>). The panel closes on <kbd>Esc</kbd> or a click outside it.

Settings has two tabs:

| Tab | What it sets |
| --- | --- |
| **Slots** | The picture and name of each slot |
| **General** | Launch at login, the slot number in the menu bar, the language |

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
| `Resources/<language>.lproj/` | Translations; English is the source text, `ko.lproj` holds Korean |
| `scripts/build-app.sh` | Builds the `.app` bundle; `--install` copies it to `/Applications` |
| `scripts/make-dmg.sh` | Builds a drag-to-install `.dmg` for releases |
| `scripts/make-icon.swift` | Regenerates `Resources/AppIcon.icns` and `docs/icon.png` |
| `docs/SPEC.md` | What the app does and how it's put together |

## Contributing

Issues and pull requests are welcome. See [CONTRIBUTING.md](CONTRIBUTING.md) for how to build, test, and send a change.

## License

[MIT](LICENSE) © Jaehyun Ahn
