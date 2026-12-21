#!/bin/bash
# Runs the end-to-end tests on this Mac: real windows, real mouse and keyboard
# input. Useful on a macOS version GitHub has no runner for yet.
#
# Before running:
#   - Quit Snaply (it would react to the same drags).
#   - Give the app you run this from (Terminal, iTerm, your IDE) Accessibility
#     access: System Settings > Privacy & Security > Accessibility.
#   - Keep your hands off the mouse and keyboard for the half minute it takes:
#     the tests move the pointer, drag a test window and press shortcuts.
set -euo pipefail
cd "$(dirname "$0")/.."
echo "macOS $(sw_vers -productVersion)"
SNAPLY_E2E=required swift test --filter SnaplyAppTests "$@"
