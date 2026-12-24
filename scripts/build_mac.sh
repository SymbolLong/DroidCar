#!/bin/bash
set -e

# Get absolute path to root directory
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"

# Read version
VERSION=$(cat "$ROOT_DIR/VERSION" | tr -d '[:space:]')
echo "Building DroidCar (安航) version $VERSION..."

cd "$ROOT_DIR/MacHost"

# Kill running instance
echo "Stopping running DroidCar..."
pkill -f "DroidCar.app/Contents/MacOS/DroidCar" 2>/dev/null || true
sleep 0.5

# Clean old build
echo "Cleaning old build..."
rm -rf .build

# Build fresh (Universal Binary: arm64 + x86_64). One invocation with both
# --arch flags: separate builds overwrite each other on the Swift 6 .build layout.
echo "Building macOS Host (universal)..."
swift build -c release --arch arm64 --arch x86_64
BIN_DIR=$(swift build -c release --arch arm64 --arch x86_64 --show-bin-path)
mkdir -p ".build/release-universal"
cp "$BIN_DIR/DroidCar" .build/release-universal/DroidCar
lipo -archs .build/release-universal/DroidCar

# Create .app bundle
APP_NAME="DroidCar"
APP_DIR="$ROOT_DIR/$APP_NAME.app"

echo "Creating app bundle..."
rm -rf "$APP_DIR"
mkdir -p "$APP_DIR/Contents/MacOS"
mkdir -p "$APP_DIR/Contents/Resources/zh-Hans.lproj"

# Copy universal binary
cp .build/release-universal/DroidCar "$APP_DIR/Contents/MacOS/"

# Copy app icon if exists
if [ -f "$ROOT_DIR/MacHost/Resources/AppIcon.icns" ]; then
    cp "$ROOT_DIR/MacHost/Resources/AppIcon.icns" "$APP_DIR/Contents/Resources/"
    echo "  ✓ App icon copied"
fi

# Copy local offline donation QR PNGs for the About page
if [ -d "$ROOT_DIR/resources/donate" ]; then
    mkdir -p "$APP_DIR/Contents/Resources/donate"
    cp "$ROOT_DIR/resources/donate/"*.png "$APP_DIR/Contents/Resources/donate/"
    echo "  ✓ Donate QR assets copied"
fi

# Localized display name for Finder/Dock
cat > "$APP_DIR/Contents/Resources/zh-Hans.lproj/InfoPlist.strings" << 'EOF'
CFBundleDisplayName = "安航";
CFBundleName = "安航";
EOF

# Create Info.plist (no Sparkle, no Bonjour, pure LAN)
cat > "$APP_DIR/Contents/Info.plist" << EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleExecutable</key>
    <string>DroidCar</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIdentifier</key>
    <string>com.zhangsl.droidcar</string>
    <key>CFBundleName</key>
    <string>安航</string>
    <key>CFBundleDisplayName</key>
    <string>安航</string>
    <key>CFBundleVersion</key>
    <string>$VERSION</string><!-- VERSION -->
    <key>CFBundleShortVersionString</key>
    <string>$VERSION</string><!-- VERSION -->
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>LSMinimumSystemVersion</key>
    <string>13.0</string>
    <key>LSUIElement</key>
    <false/>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSSupportsAutomaticGraphicsSwitching</key>
    <true/>
    <key>NSScreenCaptureUsageDescription</key>
    <string>安航需要屏幕录制权限，以采集虚拟扩展屏画面并传输到您的 Android 设备。</string>
    <key>NSLocalNetworkUsageDescription</key>
    <string>安航需要本地网络权限，以便 Android 平板在同一局域网内连接此 Mac（仅限局域网，不访问外网）。</string>
</dict>
</plist>
EOF

# Developer ID signing when SIDESCREEN_SIGN_IDENTITY is set, otherwise ad-hoc.
if [ -n "${SIDESCREEN_SIGN_IDENTITY:-}" ]; then
    echo "Signing as $SIDESCREEN_SIGN_IDENTITY..."
    "$ROOT_DIR/scripts/sign_app.sh" "$APP_DIR" "$SIDESCREEN_SIGN_IDENTITY"
    if [ -n "${APPSTORE_API_KEY_P8:-}" ]; then
        "$ROOT_DIR/scripts/notarize.sh" "$APP_DIR"
    fi
else
    echo "Ad-hoc signing (set SIDESCREEN_SIGN_IDENTITY for Developer ID)..."
    "$ROOT_DIR/scripts/sign_app.sh" "$APP_DIR" -
fi
echo "  ✓ App signed"

echo ""
echo "Build successful!"
echo ""
echo "App: $ROOT_DIR/$APP_NAME.app"
echo "To run: open $APP_NAME.app"

# Create DMG with Applications symlink
echo ""
echo "Creating DMG..."
DMG_DIR=$(mktemp -d)
cp -R "$APP_DIR" "$DMG_DIR/"
ln -s /Applications "$DMG_DIR/Applications"
DMG_PATH="$ROOT_DIR/DroidCar-${VERSION}-mac-universal.dmg"
hdiutil create -volname "安航 DroidCar" -srcfolder "$DMG_DIR" -ov -format UDZO "$DMG_PATH"
if [ -n "${SIDESCREEN_SIGN_IDENTITY:-}" ]; then
    codesign --sign "$SIDESCREEN_SIGN_IDENTITY" --timestamp "$DMG_PATH"
    [ -n "${APPSTORE_API_KEY_P8:-}" ] && "$ROOT_DIR/scripts/notarize.sh" "$DMG_PATH"
fi
rm -rf "$DMG_DIR"
echo "DMG: $DMG_PATH"
