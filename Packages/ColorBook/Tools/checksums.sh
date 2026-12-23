#!/bin/sh
# Proves that this copy of ColorBook is the shared one, unchanged.
#   Tools/checksums.sh          checks every file against CHECKSUMS (run this in CI)
#   Tools/checksums.sh --write  rewrites CHECKSUMS (only in the shared copy, with a new VERSION)
set -eu
cd "$(dirname "$0")/.."
if command -v sha256sum >/dev/null 2>&1; then sum="sha256sum"; else sum="shasum -a 256"; fi
list() {
    find . -type f ! -path './.build/*' ! -path './.swiftpm/*' ! -name CHECKSUMS ! -name Package.resolved \
        ! -name .DS_Store | LC_ALL=C sort | while IFS= read -r file; do $sum "$file"; done
}
if [ "${1:-}" = "--write" ]; then
    list > CHECKSUMS
    echo "wrote CHECKSUMS for ColorBook $(cat VERSION)"
else
    list | diff CHECKSUMS - || { echo "ColorBook differs from the shared copy $(cat VERSION)" >&2; exit 1; }
    echo "ColorBook $(cat VERSION) is unchanged"
fi
