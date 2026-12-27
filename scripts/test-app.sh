#!/usr/bin/env bash
# Builds the app and runs its UI tests on one kind of device: iphone, ipad, or mac.
# With store-iphone or store-ipad, takes only the App Store's pictures, on the screens the App Store asks for.
# The pictures the UI tests take are saved in .build/pictures-<device>.
set -euo pipefail
cd "$(dirname "$0")/.."
device="${1:?usage: scripts/test-app.sh iphone|ipad|mac|store-iphone|store-ipad}"
only=()

case "$device" in
    iphone) family='iPhone' ;;
    ipad) family='iPad' ;;
    store-iphone) family='iPhone [0-9]+ Pro Max'; only=(-only-testing:NomenclatureUITests/StoreTests) ;;
    store-ipad) family='iPad Pro 13'; only=(-only-testing:NomenclatureUITests/StoreTests) ;;
    mac) family='' ;;
    *) echo "unknown device $device" >&2; exit 2 ;;
esac
if [ -n "$family" ]; then
    id=$(xcrun simctl list devices available | grep -E "^ +$family" | tail -1 | grep -Eo '[A-F0-9-]{36}')
    xcrun simctl boot "$id" 2>/dev/null || true
    xcrun simctl bootstatus "$id" -b >/dev/null
    destination="platform=iOS Simulator,id=$id"
else
    destination='platform=macOS'
fi

mkdir -p .build
xcodegen generate
result=".build/$device.xcresult"
rm -rf "$result" ".build/pictures-$device"
status=0
xcodebuild test \
    -project Nomenclature.xcodeproj -scheme Nomenclature -destination "$destination" \
    -derivedDataPath .build/DerivedData -resultBundlePath "$result" \
    ${only[@]+"${only[@]}"} \
    -test-timeouts-enabled YES -default-test-execution-time-allowance 300 \
    CODE_SIGN_IDENTITY=- CODE_SIGNING_ALLOWED="$([ "$device" = mac ] && echo YES || echo NO)" \
    >".build/$device.log" 2>&1 || status=$?
grep -E "error:|Test Case .*(passed|failed)|\*\* TEST" ".build/$device.log" | sort -u | tail -60 || true
[ -d "$result" ] && xcrun xcresulttool export attachments --path "$result" --output-path ".build/pictures-$device" || true
exit "$status"
