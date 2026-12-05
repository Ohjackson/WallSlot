# Contributing to WallSlot

Thanks for helping out! Bug reports, ideas, translations and code are all welcome.

## Reporting bugs and requesting features

Open an [issue](https://github.com/Ohjackson/WallSlot/issues/new). For bugs, include your macOS version, how many displays you use, and steps to reproduce.

## Making a change

1. Fork the repository and create a branch from `main`.
2. Make your change (see the guidelines below).
3. Build and run the tests:

   ```bash
   swift build
   swift test
   ```

4. To try the real app bundle (icon, menu bar item, login item), run `./scripts/build-app.sh --install`. It quits and replaces `/Applications/WallSlot.app`. A development build uses the same slots and settings as an installed copy (`~/Library/Application Support/WallSlot/`), so back that folder up first if you care about your slots.
5. Open a pull request against `main` and describe what changed and how you checked it.

## Guidelines

- **No dependencies.** WallSlot is AppKit, SwiftUI and the Swift standard library only.
- **No warnings.** `swift build -c release` should finish cleanly under Swift 6 strict concurrency.
- **Keep it small.** WallSlot is nine slots and a lock trigger, not a wallpaper manager. Open an issue before starting large features so we can agree on the approach.
- **Never lose slots.** Slot pictures are copied into the app's folder; changes to how slots are saved must keep reading what older versions wrote.
- **UI text.** Write interface text in English with `L("…")` and add the Korean line to `Resources/ko.lproj/Localizable.strings`. To add a language, add `Resources/<code>.lproj/Localizable.strings`, add a case to `AppLanguageChoice`, and list the code under `CFBundleLocalizations` in `scripts/build-app.sh`.
- **Icon.** Edit `scripts/make-icon.swift` and run `swift scripts/make-icon.swift` rather than editing the generated files.

## License

By contributing, you agree that your contributions will be licensed under the [MIT License](LICENSE).
