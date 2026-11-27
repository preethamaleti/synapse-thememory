#!/bin/bash
set -e

DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )/.." && pwd )"
cd "$DIR"

echo "=========================================="
echo " Packaging Synapse DMG Installer"
echo "=========================================="

# 1. Build latest app bundle
"$DIR/scripts/build.sh"

APP_BUNDLE="$DIR/build/Synapse.app"
DMG_OUTPUT="$DIR/build/Synapse-1.0.0.dmg"
STAGING_DIR="$DIR/build/dmg_staging"

if [ ! -d "$APP_BUNDLE" ]; then
  echo "❌ Error: App bundle not found at $APP_BUNDLE"
  exit 1
fi

# 2. Prepare staging directory
echo "==> Preparing DMG staging environment..."
rm -rf "$STAGING_DIR"
mkdir -p "$STAGING_DIR"

echo "==> Copying application bundle..."
cp -R "$APP_BUNDLE" "$STAGING_DIR/"
xattr -cr "$STAGING_DIR/Synapse.app" 2>/dev/null || true

echo "==> Creating /Applications symlink..."
ln -s /Applications "$STAGING_DIR/Applications"

echo "==> Writing FIRST_LAUNCH_INSTRUCTIONS.txt..."
cat << 'EOF' > "$STAGING_DIR/FIRST_LAUNCH_INSTRUCTIONS.txt"
============================================================
              SYNAPSE FOR macOS — FIRST LAUNCH
============================================================

Thank you for downloading Synapse!

IMPORTANT FIRST STEP:
▶ Drag "Synapse.app" into the "Applications" folder shortcut above!
  (Always run Synapse from /Applications, not directly from this DMG).

------------------------------------------------------------
BYPASSING THE ONE-TIME MACOS GATEKEEPER PROMPT:
------------------------------------------------------------
On modern macOS (Sequoia & Sonoma), Apple displays a one-time dialog:
"“Synapse” Not Opened: Apple could not verify “Synapse” is free of malware"

You can approve it in 5 seconds using either method:

▶ METHOD 1: TERMINAL COMMAND (Fastest • 1-Click Fix)
  1. Open Terminal (⌘ Space, type Terminal).
  2. Paste this command and press Enter:
     xattr -cr /Applications/Synapse.app

  (This clears the download quarantine flag).

  AFTER RUNNING THIS COMMAND:
  3. Open Finder → Applications → Right-click Synapse → Open.
  4. Enable Auto-Paste permission when prompted in System Settings.

▶ METHOD 2: SYSTEM SETTINGS (No Terminal needed)
  1. When the "Synapse Not Opened" alert appears, click "Done".
  2. Open Apple Menu () → System Settings → Privacy & Security.
  3. Scroll down to "Security".
  4. Next to "Synapse was blocked...", click [Open Anyway].
  5. Enter your Mac password / Touch ID, then click [Open].

------------------------------------------------------------
AUTO-PASTE PERMISSION (Accessibility):
------------------------------------------------------------
Synapse uses macOS Accessibility solely to type ⌘V into your target
app when you press Enter or ⌘1..⌘9. When prompted, toggle "Synapse"
to ON in System Settings → Privacy & Security → Accessibility.

============================================================
  Shortcut to toggle Synapse: Hold ⌘V for ~350ms
  Quick Paste top items:      ⌘1, ⌘2, ⌘3 ... ⌘9
============================================================
EOF

# 3. Create compressed UDZO DMG using hdiutil
echo "==> Creating compressed disk image..."
rm -f "$DMG_OUTPUT"
hdiutil create \
  -volname "Synapse" \
  -srcfolder "$STAGING_DIR" \
  -ov \
  -format UDZO \
  "$DMG_OUTPUT"

# 4. Clean up staging directory
rm -rf "$STAGING_DIR"

# 5. Copy to website downloads
mkdir -p "$DIR/website/downloads"
cp "$DMG_OUTPUT" "$DIR/website/downloads/Synapse-1.0.0.dmg"
rm -f "$DIR/website/downloads/MemoryClip-1.0.0.dmg" "$DIR/build/MemoryClip-1.0.0.dmg"

echo ""
echo "=========================================="
echo "🎉 DMG Packaging Complete!"
echo "   Artifact: $DMG_OUTPUT"
echo "   Website:  $DIR/website/downloads/Synapse-1.0.0.dmg"
ls -lh "$DMG_OUTPUT"
echo "=========================================="
