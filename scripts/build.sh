#!/bin/bash
set -e

DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )/.." && pwd )"
cd "$DIR"

echo "=========================================="
echo " Building MemoryClip (Universal 2: arm64 + x86_64, macOS 12+)"
echo "=========================================="

BUILD_DIR="$DIR/.build"
APP_BUNDLE="$DIR/build/MemoryClip.app"
VFS_OVERLAY="$DIR/.build-tools/vfs.yaml"
SDK_PATH="/Library/Developer/CommandLineTools/SDKs/MacOSX.sdk"
TARGET_ARM64="arm64-apple-macos12.0"
TARGET_X86="x86_64-apple-macos12.0"

mkdir -p "$BUILD_DIR/arm64"
mkdir -p "$BUILD_DIR/x86_64"
mkdir -p "$BUILD_DIR/bin"
mkdir -p "$DIR/build"

# 1. Compile MemoryClipCore Library for arm64 & x86_64
echo "==> [1/4] Compiling MemoryClipCore for arm64 & x86_64..."
swiftc -vfsoverlay "$VFS_OVERLAY" \
  -sdk "$SDK_PATH" \
  -target "$TARGET_ARM64" \
  -parse-as-library \
  -Xlinker -install_name -Xlinker "@rpath/libMemoryClipCore.dylib" \
  -emit-module -emit-module-path "$BUILD_DIR/arm64/MemoryClipCore.swiftmodule" \
  -emit-library -o "$BUILD_DIR/arm64/libMemoryClipCore.dylib" \
  -framework AppKit -framework Vision -framework ServiceManagement \
  -lsqlite3 \
  Sources/MemoryClipCore/Models/*.swift \
  Sources/MemoryClipCore/Database/*.swift \
  Sources/MemoryClipCore/Security/*.swift \
  Sources/MemoryClipCore/Clipboard/*.swift \
  Sources/MemoryClipCore/Search/*.swift \
  Sources/MemoryClipCore/Storage/*.swift \
  Sources/MemoryClipCore/Services/*.swift

swiftc -vfsoverlay "$VFS_OVERLAY" \
  -sdk "$SDK_PATH" \
  -target "$TARGET_X86" \
  -parse-as-library \
  -Xlinker -install_name -Xlinker "@rpath/libMemoryClipCore.dylib" \
  -emit-module -emit-module-path "$BUILD_DIR/x86_64/MemoryClipCore.swiftmodule" \
  -emit-library -o "$BUILD_DIR/x86_64/libMemoryClipCore.dylib" \
  -framework AppKit -framework Vision -framework ServiceManagement \
  -lsqlite3 \
  Sources/MemoryClipCore/Models/*.swift \
  Sources/MemoryClipCore/Database/*.swift \
  Sources/MemoryClipCore/Security/*.swift \
  Sources/MemoryClipCore/Clipboard/*.swift \
  Sources/MemoryClipCore/Search/*.swift \
  Sources/MemoryClipCore/Storage/*.swift \
  Sources/MemoryClipCore/Services/*.swift

# Create Universal MemoryClipCore dylib
lipo -create -output "$BUILD_DIR/libMemoryClipCore.dylib" \
  "$BUILD_DIR/arm64/libMemoryClipCore.dylib" \
  "$BUILD_DIR/x86_64/libMemoryClipCore.dylib"

# 2. Compile and run test suite natively on host
echo "==> [2/4] Running test suite..."
swiftc -vfsoverlay "$VFS_OVERLAY" \
  -sdk "$SDK_PATH" \
  -target "$TARGET_ARM64" \
  -parse-as-library \
  -framework AppKit -framework Vision -framework ServiceManagement \
  -I "$BUILD_DIR/arm64" -L "$BUILD_DIR" -lMemoryClipCore -lsqlite3 \
  -Xlinker -rpath -Xlinker "$BUILD_DIR" \
  Tests/MemoryClipTests/Main.swift \
  -o "$BUILD_DIR/bin/test_runner"

"$BUILD_DIR/bin/test_runner"

# 3. Compile Synapse Executable for arm64 & x86_64
echo "==> [3/4] Compiling Synapse App for arm64 & x86_64..."
swiftc -vfsoverlay "$VFS_OVERLAY" \
  -sdk "$SDK_PATH" \
  -target "$TARGET_ARM64" \
  -parse-as-library \
  -I "$BUILD_DIR/arm64" -L "$BUILD_DIR" -lMemoryClipCore -lsqlite3 \
  -framework AppKit -framework SwiftUI -framework Carbon -framework Vision -framework ServiceManagement \
  -Xlinker -rpath -Xlinker "@executable_path/../Frameworks" \
  Sources/MemoryClipApp/UI/*.swift \
  Sources/MemoryClipApp/App/*.swift \
  -o "$BUILD_DIR/arm64/Synapse"

swiftc -vfsoverlay "$VFS_OVERLAY" \
  -sdk "$SDK_PATH" \
  -target "$TARGET_X86" \
  -parse-as-library \
  -I "$BUILD_DIR/x86_64" -L "$BUILD_DIR" -lMemoryClipCore -lsqlite3 \
  -framework AppKit -framework SwiftUI -framework Carbon -framework Vision -framework ServiceManagement \
  -Xlinker -rpath -Xlinker "@executable_path/../Frameworks" \
  Sources/MemoryClipApp/UI/*.swift \
  Sources/MemoryClipApp/App/*.swift \
  -o "$BUILD_DIR/x86_64/Synapse"

# Create Universal App binary
lipo -create -output "$BUILD_DIR/bin/Synapse" \
  "$BUILD_DIR/arm64/Synapse" \
  "$BUILD_DIR/x86_64/Synapse"

# 4. Package macOS App Bundle
echo "==> [4/4] Assembling Universal Synapse.app bundle..."
APP_BUNDLE="$DIR/build/Synapse.app"
rm -rf "$APP_BUNDLE"
mkdir -p "$APP_BUNDLE/Contents/MacOS"
mkdir -p "$APP_BUNDLE/Contents/Frameworks"
mkdir -p "$APP_BUNDLE/Contents/Resources"

cp "$BUILD_DIR/bin/Synapse" "$APP_BUNDLE/Contents/MacOS/Synapse"
cp "$BUILD_DIR/libMemoryClipCore.dylib" "$APP_BUNDLE/Contents/Frameworks/libMemoryClipCore.dylib"
if [ -f "$DIR/Resources/AppIcon.icns" ]; then
  cp "$DIR/Resources/AppIcon.icns" "$APP_BUNDLE/Contents/Resources/AppIcon.icns"
fi

# Fix dylib id and rpath
install_name_tool -id "@rpath/libMemoryClipCore.dylib" "$APP_BUNDLE/Contents/Frameworks/libMemoryClipCore.dylib"
install_name_tool -change ".build/libMemoryClipCore.dylib" "@rpath/libMemoryClipCore.dylib" "$APP_BUNDLE/Contents/MacOS/Synapse" 2>/dev/null || true

cat << 'EOF' > "$APP_BUNDLE/Contents/Info.plist"
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleExecutable</key>
    <string>Synapse</string>
    <key>CFBundleIdentifier</key>
    <string>com.synapse.app</string>
    <key>CFBundleName</key>
    <string>Synapse</string>
    <key>CFBundleDisplayName</key>
    <string>Synapse</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>1.0.0</string>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>LSMinimumSystemVersion</key>
    <string>12.0</string>
    <key>LSUIElement</key>
    <true/>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSHumanReadableCopyright</key>
    <string>Copyright © 2026 Synapse. All rights reserved.</string>
</dict>
</plist>
EOF

chmod +x "$APP_BUNDLE/Contents/MacOS/Synapse"

# 5. Code Sign with stable designated requirement (Essential for macOS Accessibility / TCC)
echo "==> Signing app bundle with designated requirement..."
codesign --force -s - -i "com.synapse.app" -r='designated => identifier "com.synapse.app"' "$APP_BUNDLE/Contents/Frameworks/libMemoryClipCore.dylib"
codesign --force --deep -s - -i "com.synapse.app" -r='designated => identifier "com.synapse.app"' "$APP_BUNDLE"

rm -rf "$DIR/build/MemoryClip.app"

echo ""
echo "🎉 Universal Build succeeded! Architectures:"
lipo -info "$APP_BUNDLE/Contents/MacOS/Synapse"
lipo -info "$APP_BUNDLE/Contents/Frameworks/libMemoryClipCore.dylib"
echo "Output at: $APP_BUNDLE"

