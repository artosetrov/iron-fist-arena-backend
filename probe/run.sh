#!/bin/bash
# Builds the probe for the simulator and runs it there.
set -e
cd "$(dirname "$0")"
sudo xcode-select -switch /Applications/Xcode.app
APP="$RUNNER_TEMP/Probe.app"; mkdir -p "$APP"
build() { xcrun -sdk iphonesimulator swiftc -parse-as-library -O -target arm64-apple-ios17.0-simulator "$@" probe.swift -o "$APP/Probe" > build.log 2>&1; local ok=$?; grep -A4 "error\|warning.*actor\|warning.*isolat\|warning.*Sendable" build.log | head -80; return $ok; }
build
cat > "$APP/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>com.example.probe</string><key>CFBundleExecutable</key><string>Probe</string>
<key>CFBundleName</key><string>Probe</string><key>CFBundlePackageType</key><string>APPL</string><key>CFBundleVersion</key><string>1</string>
<key>CFBundleShortVersionString</key><string>1.0</string><key>MinimumOSVersion</key><string>17.0</string><key>UILaunchScreen</key><dict/>
<key>UIApplicationSceneManifest</key><dict><key>UIApplicationSupportsMultipleScenes</key><false/></dict>
<key>LSRequiresIPhoneOS</key><true/><key>UIDeviceFamily</key><array><integer>1</integer></array>
</dict></plist>
PLIST
codesign -s - --force "$APP"
ID=$(xcrun simctl list devices available -j | python3 -c "import json,sys; print(next(d['udid'] for r,ds in json.load(sys.stdin)['devices'].items() if 'iOS' in r for d in ds if d['name'].endswith('Pro')))")
for i in 1 2 3; do xcrun simctl bootstatus "$ID" -b | tail -1; xcrun simctl install "$ID" "$APP" && break; sleep 5; done
xcrun simctl list devices booted
go() {
  echo "######## $1"
  SIMCTL_CHILD_PROBE=$1 xcrun simctl launch --console-pty --terminate-running-process "$ID" com.example.probe > out-$1.txt 2>&1 &
  local app=$!
  if [ "$1" = views ]; then
    for n in 0 1 2 3 4; do
      for _ in $(seq 120); do grep -q "LOOK $n" out-views.txt && break; sleep 1; done
      sleep 2; P=$(pgrep -f "Probe.app/Probe" | tail -1)
      echo "look $n: $(heap -s $P 2>/dev/null | grep -E 're::ecs2::Entity  |MeshAsset  |re::ecs2::NetworkComponent  ' | tr -s ' ' | tr '\n' ';') $(leaks $P 2>/dev/null | grep 'total leaked')"
    done
  fi
  # A crash leaves nobody to end it.
  for _ in $(seq 300); do kill -0 $app 2>/dev/null || break; sleep 1; done; kill $app 2>/dev/null || true
  grep -v "^$" out-$1.txt || true
}
go new; go threshold; go program; go coat; go coatpic; go looks; go views
