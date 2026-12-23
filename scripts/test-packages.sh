#!/usr/bin/env bash
# Checks and tests everything that needs no Mac: the book, the shared package, the rules, the bots, and the desk.
set -euo pipefail
cd "$(dirname "$0")/.."
python3 -I Tools/book/build.py --check
sh Packages/ColorBook/Tools/checksums.sh
swift test --package-path Packages/ColorBook
swift test --package-path Packages/Voyage
