#!/usr/bin/env bash
# Usage: scripts/run_app.sh <simulator name> [launch arguments...]
# Builds Debug, installs and launches on that simulator only, then prints a screenshot path.
set -euo pipefail

bundle_id=dev.rerack.app

if [ $# -lt 1 ]; then
    echo "usage: $0 <simulator name> [launch arguments...]" >&2
    exit 64
fi
name=$1
shift
cd "$(dirname "$0")/.."

udid=$(xcrun simctl list devices available -j | python3 -c '
import json, sys
for devices in json.load(sys.stdin)["devices"].values():
    for device in devices:
        if device["name"] == sys.argv[1]:
            print(device["udid"])
            sys.exit()
sys.exit("no simulator named " + sys.argv[1])
' "$name")

# Boots it if needed and waits until it is ready.
xcrun simctl bootstatus "$udid" -b >&2
xcodebuild -project ReRack.xcodeproj -scheme ReRack -destination "platform=iOS Simulator,id=$udid" \
    -derivedDataPath .derived -quiet build >&2
xcrun simctl install "$udid" .derived/Build/Products/Debug-iphonesimulator/ReRack.app
xcrun simctl launch --terminate-running-process "$udid" "$bundle_id" ${1+"$@"} >&2
sleep 2

mkdir -p shots
shot="$PWD/shots/$name-$(date +%H%M%S).png"
xcrun simctl io "$udid" screenshot "$shot" >&2
echo "$shot"
