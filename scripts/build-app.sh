#!/bin/bash
# Builds WallSlot.app into ./build.noindex. With --install, replaces /Applications/WallSlot.app and launches it.
set -euo pipefail

cd "$(dirname "$0")/.."
APP="build.noindex/WallSlot.app" # .noindex keeps Spotlight from listing a second copy
VERSION="1.0"

swift build -c release

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp .build/release/WallSlot "$APP/Contents/MacOS/WallSlot"
if [[ -f Resources/AppIcon.icns ]]; then
    cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
fi
# Translations: Resources/<language>.lproj/Localizable.strings, read through Bundle.main.
for lproj in Resources/*.lproj; do
    cp -R "$lproj" "$APP/Contents/Resources/"
done

cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>en</string>
    <key>CFBundleLocalizations</key>
    <array>
        <string>en</string>
        <string>ko</string>
    </array>
    <key>CFBundleIdentifier</key>
    <string>dev.micheal.WallSlot</string>
    <key>CFBundleName</key>
    <string>WallSlot</string>
    <key>CFBundleDisplayName</key>
    <string>WallSlot</string>
    <key>CFBundleExecutable</key>
    <string>WallSlot</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>${VERSION}</string>
    <key>CFBundleVersion</key>
    <string>${VERSION}</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>LSUIElement</key>
    <true/>
    <key>NSHumanReadableCopyright</key>
    <string>MIT License</string>
</dict>
</plist>
PLIST

# A real signing identity keeps the app's identity the same across builds, so the login item
# stays registered after an update. Set WALLSLOT_SIGN_IDENTITY to choose one; otherwise the first
# Apple Development certificate is used, or an ad-hoc signature without one
# (which macOS treats as a new app on every build).
IDENTITY="${WALLSLOT_SIGN_IDENTITY:-$(security find-identity -v -p codesigning 2>/dev/null \
    | awk '/"Apple Development/ { print $2; exit }')}"
codesign --force --sign "${IDENTITY:--}" "$APP"
echo "Built $APP${IDENTITY:+ (signed with a development certificate)}"

if [[ "${1:-}" == "--install" ]]; then
    DEST="/Applications/WallSlot.app"
    pkill -TERM -x WallSlot 2>/dev/null || true
    for _ in {1..20}; do pgrep -x WallSlot >/dev/null || break; sleep 0.1; done
    rm -rf "$DEST"
    cp -R "$APP" "$DEST"
    open "$DEST"
    echo "Installed and launched $DEST"
fi
