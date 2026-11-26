#!/bin/sh
set -eu

source_dir=$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)
app=${1:-"$source_dir/AutocompleteLab.app"}

swift build -c release --package-path "$source_dir"
bin_dir=$(swift build -c release --show-bin-path --package-path "$source_dir")
mkdir -p "$app/Contents/MacOS"
cp "$bin_dir/AutocompleteLab" "$app/Contents/MacOS/AutocompleteLab"
cat > "$app/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleDisplayName</key><string>补全实验</string>
  <key>CFBundleName</key><string>Autocomplete Lab</string>
  <key>CFBundleExecutable</key><string>AutocompleteLab</string>
  <key>CFBundleIdentifier</key><string>local.clef.autocompletelab</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>1.0</string>
  <key>CFBundleVersion</key><string>1</string>
  <key>LSMinimumSystemVersion</key><string>26.0</string>
  <key>NSHighResolutionCapable</key><true/>
</dict>
</plist>
PLIST
codesign --force --sign - "$app"
