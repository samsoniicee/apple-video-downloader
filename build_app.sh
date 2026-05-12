#!/bin/bash
# Builds AppleVideoDownloader.app from Swift source — no Xcode project needed.
set -e

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
SRC="$SCRIPT_DIR/AppleVideoDownloader/Sources/main.swift"
PLIST="$SCRIPT_DIR/AppleVideoDownloader/Info.plist"
APP="$SCRIPT_DIR/AppleVideoDownloader.app"
BINARY="$APP/Contents/MacOS/AppleVideoDownloader"
ICNS="$SCRIPT_DIR/AppIcon.icns"

echo "🔨 Building AppleVideoDownloader.app..."

# --- Generate icon if not present ---
if [ ! -f "$ICNS" ]; then
    echo "🎨 Generating app icon..."
    python3 "$SCRIPT_DIR/make_icon.py"
fi

# --- Create .app bundle structure ---
mkdir -p "$APP/Contents/MacOS"
mkdir -p "$APP/Contents/Resources"

# --- Compile arm64 ---
swiftc "$SRC" \
    -o "$BINARY" \
    -framework AppKit \
    -framework Foundation \
    -framework UserNotifications \
    -target arm64-apple-macos12.0

# --- Also compile x86_64 and merge (universal binary) ---
if swiftc "$SRC" \
    -o "${BINARY}_x86" \
    -framework AppKit \
    -framework Foundation \
    -framework UserNotifications \
    -target x86_64-apple-macos12.0 2>/dev/null; then
    lipo -create -output "${BINARY}_fat" "$BINARY" "${BINARY}_x86"
    mv "${BINARY}_fat" "$BINARY"
    rm -f "${BINARY}_x86"
    echo "   ✅ Universal binary (arm64 + x86_64)"
else
    echo "   ✅ arm64 binary"
fi

# --- Copy Info.plist and icon ---
cp "$PLIST" "$APP/Contents/Info.plist"
if [ -f "$ICNS" ]; then
    cp "$ICNS" "$APP/Contents/Resources/AppIcon.icns"
fi

# --- Strip iCloud extended attributes (breaks codesign) ---
xattr -cr "$APP"

# --- Ad-hoc sign ---
codesign --force --deep --sign - "$APP"

echo ""
echo "✅ Done! App is at:"
echo "   $APP"
echo ""
echo "Double-click it, or drag it to /Applications."
echo "The download icon will appear in your menu bar."
