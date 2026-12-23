#!/usr/bin/env bash
# Formatting and lint, both strict. Packages/ColorBook is an unchanged copy, so it is left out.
set -euo pipefail
cd "$(dirname "$0")/.."
swift format lint --strict --recursive --configuration .swift-format \
    App Tests Packages/Voyage/Package.swift Packages/Voyage/Sources Packages/Voyage/Tests
swiftlint --strict --quiet
