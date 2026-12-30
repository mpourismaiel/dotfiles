#!/bin/sh
# Makes ~/Applications/Pill.app. Opening it starts the Pill, or restarts it if it is
# already running.
set -eu
apps="${PILL_APPS:-$HOME/Applications}"
hammerspoon=/Applications/Hammerspoon.app
app="$apps/Pill.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
[ ! -f "$hammerspoon/Contents/Resources/AppIcon.icns" ] || cp "$hammerspoon/Contents/Resources/AppIcon.icns" "$app/Contents/Resources/icon.icns"
cat > "$app/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>pill</string>
<key>CFBundleIconFile</key><string>icon</string>
<key>CFBundleIdentifier</key><string>pill-mac.pill</string>
<key>CFBundleName</key><string>Pill</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>1.0</string>
<key>LSUIElement</key><true/>
</dict></plist>
PLIST
cat > "$app/Contents/MacOS/pill" <<'RUN'
#!/bin/sh
# Opening Hammerspoon while it runs changes nothing, so quit it first.
running() { pgrep -x Hammerspoon >/dev/null; }
wait_gone() { n=0; while running && [ "$n" -lt "$1" ]; do sleep 1; n=$((n + 1)); done; }
if running; then
  pkill -x Hammerspoon; wait_gone 8
  if running; then pkill -9 -x Hammerspoon; wait_gone 5; fi
fi
exec open -a Hammerspoon
RUN
chmod 755 "$app/Contents/MacOS/pill"
echo "Made $app. Open it from Spotlight whenever the Pill is missing."
