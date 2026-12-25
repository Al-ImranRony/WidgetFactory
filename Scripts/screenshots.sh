#!/bin/bash
# Regenerates the app screenshots in docs/screenshots by running the screen-tour UI test.
#
# usage: Scripts/screenshots.sh [simulator name or UDID]      default: iPhone 17

set -euo pipefail
cd "$(dirname "$0")/.."

device="${1:-iPhone 17}"
if [[ "$device" =~ ^[0-9A-F-]{36}$ ]]; then destination="id=$device"; else destination="name=$device"; fi

result="$(mktemp -d)/ScreenTour.xcresult"
xcodebuild test \
  -project WidgetFactory.xcodeproj \
  -scheme WidgetFactory \
  -destination "platform=iOS Simulator,$destination" \
  -only-testing:WidgetFactoryUITests/ScreenTourUITests \
  -parallel-testing-enabled NO \
  -resultBundlePath "$result" \
  | grep -E "Test Case|error:|\*\* TEST" || true

Scripts/export_screenshots.py "$result" docs/screenshots
