#!/usr/bin/env bash
# Picks the newest finished Xcode on a CI Mac for this step and later ones. The age check needs Xcode 26.5 or later.
set -euo pipefail
best=''
newest=0
for app in /Applications/Xcode*.app; do
    case "$app" in *[Bb]eta*) continue ;; esac
    version=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$app/Contents/Info.plist" 2>/dev/null) || continue
    number=$(printf '%s' "$version" | awk -F. '{ print $1 * 10000 + $2 * 100 + $3 }')
    if [ "$number" -gt "$newest" ]; then newest=$number; best=$app; fi
done
if [ "$newest" -lt 260500 ]; then echo "Xcode 26.5 or later is needed; the newest here is $best" >&2; exit 1; fi
export DEVELOPER_DIR="$best/Contents/Developer"
if [ -n "${GITHUB_ENV:-}" ]; then echo "DEVELOPER_DIR=$DEVELOPER_DIR" >> "$GITHUB_ENV"; fi
xcodebuild -version
