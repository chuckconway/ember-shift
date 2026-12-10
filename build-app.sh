#!/bin/zsh
# Builds Ember Shift.app (release) with hardened runtime, signs it, installs it to /Applications
# (see scripts/install-app.sh), and launches that copy.
#
#   SIGN_IDENTITY  codesign identity; default "-" (ad hoc). release.sh passes a Developer ID.
#   INSTALL=0      build and sign only; leave /Applications alone.
#   UNIVERSAL=1    build for Apple silicon and Intel; release.sh sets it.
set -euo pipefail
cd "${0:A:h}"

identity="${SIGN_IDENTITY:--}"
version="$(<VERSION)"
build_number="${BUILD_NUMBER:-1}"

swift run -c release EmberChecks
swift run EmberKitChecks  # debug: it uses @testable import
if [[ "${UNIVERSAL:-0}" == 1 ]]; then
  # One architecture at a time, copying each binary out before the next build replaces it.
  for arch in arm64 x86_64; do
    swift build -c release --product Ember --triple "$arch-apple-macosx15.0"
    cp "$(swift build -c release --product Ember --triple "$arch-apple-macosx15.0" --show-bin-path)/Ember" ".build/Ember-$arch"
  done
  binary=.build/Ember-universal
  lipo -create -output "$binary" .build/Ember-arm64 .build/Ember-x86_64
  [[ "$(lipo -archs "$binary")" == "x86_64 arm64" ]] || { echo "Not universal: $(lipo -archs "$binary")" >&2; exit 1; }
else
  swift build -c release --product Ember
  binary=.build/release/Ember
fi

app="build/Ember Shift.app"
rm -rf "$app"
mkdir -p "$app/Contents/MacOS"
cp "$binary" "$app/Contents/MacOS/Ember"
cat > "$app/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleIdentifier</key><string>com.cconway.ember</string>
  <key>CFBundleName</key><string>Ember Shift</string>
  <key>CFBundleDisplayName</key><string>Ember Shift</string>
  <key>CFBundleExecutable</key><string>Ember</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>$version</string>
  <key>CFBundleVersion</key><string>$build_number</string>
  <key>LSMinimumSystemVersion</key><string>15.0</string>
  <key>LSUIElement</key><true/>
  <key>NSLocationUsageDescription</key><string>Ember Shift uses your approximate location to compute sunrise and sunset.</string>
  <key>NSLocationWhenInUseUsageDescription</key><string>Ember Shift uses your approximate location to compute sunrise and sunset.</string>
</dict>
</plist>
PLIST

# Hardened runtime is what notarization requires; using it for ad hoc builds too surfaces entitlement problems early.
sign_flags=(--force --options runtime --entitlements Ember.entitlements --sign "$identity")
[[ "$identity" != "-" ]] && sign_flags+=(--timestamp)
codesign "${sign_flags[@]}" "$app"
codesign --verify --strict "$app"
echo "Signed $app ($identity)"

[[ "${INSTALL:-1}" == 0 ]] && exit 0
scripts/test-install.sh
pkill -x Ember 2>/dev/null && sleep 1 || true
scripts/install-app.sh "$app"
# Launch the installed copy, never build/: launching registers an app with LaunchServices,
# which is how duplicate registrations appeared.
open "/Applications/Ember Shift.app"
