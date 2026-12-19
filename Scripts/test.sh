#!/bin/bash
# Run on the Mac with Xcode. A new bundle ID isolates PINs and timers from the preview.
set -euo pipefail
cd "$(dirname "$0")/.."
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"

if [ "$#" -ne 1 ]; then
    echo "Usage: $0 <simulator-UDID>" >&2
    exit 2
fi
device="$1"
xcrun simctl bootstatus "$device" -b
swift test

app_id="app.onemoreminute.HappyTime.test$(uuidgen | tr -d '-')"
cleanup_test_build() {
    xcrun simctl uninstall "$device" "$app_id" >/dev/null 2>&1 || true
    xcrun simctl uninstall "$device" "$app_id.HappyTimeUITests.xctrunner" >/dev/null 2>&1 || true
}
trap cleanup_test_build EXIT

xcodebuild -project HappyTime.xcodeproj -scheme HappyTime \
    -destination "platform=iOS Simulator,id=$device" \
    -derivedDataPath "$PWD/build/DerivedData" -jobs 4 \
    -parallel-testing-enabled NO APP_BUNDLE_ID="$app_id" test

xcodebuild -project HappyTime.xcodeproj -scheme HappyTime \
    -destination 'generic/platform=iOS' -configuration Release \
    -derivedDataPath "$PWD/build/DeviceData" -jobs 4 \
    CODE_SIGNING_ALLOWED=NO build
