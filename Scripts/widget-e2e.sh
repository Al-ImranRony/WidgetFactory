#!/bin/bash
# Runs the widget end-to-end test and refreshes its two screenshots in docs/screenshots.
#
# The test adds the app's widgets to the Home Screen through SpringBoard, so it needs a simulator
# it can rearrange, and it starts from a clean install so the sample data is in a known state.
# The app and its widgets are removed again afterwards.
#
# usage: Scripts/widget-e2e.sh <simulator UDID>      list them with: xcrun simctl list devices

set -euo pipefail
cd "$(dirname "$0")/.."

device="${1:?Pass the UDID of the simulator to use}"
bundle_id="com.ron.WidgetFactory"

xcrun simctl boot "$device" 2>/dev/null || true
xcrun simctl bootstatus "$device" >/dev/null
xcrun simctl uninstall "$device" "$bundle_id" 2>/dev/null || true

result="$(mktemp -d)/WidgetEndToEnd.xcresult"
status=0
# xcodebuild passes TEST_RUNNER_<NAME> to the test process as <NAME>.
TEST_RUNNER_WIDGET_E2E=1 xcodebuild test \
  -project WidgetFactory.xcodeproj \
  -scheme WidgetFactory \
  -destination "platform=iOS Simulator,id=$device" \
  -only-testing:WidgetFactoryUITests/WidgetEndToEndUITests \
  -parallel-testing-enabled NO \
  -collect-test-diagnostics never \
  -resultBundlePath "$result" \
  | grep -E "Test Case|error:|\*\* TEST" || status=$?

Scripts/export_screenshots.py "$result" docs/screenshots || true

# Uninstalling the app also takes its widgets off the Home Screen.
xcrun simctl boot "$device" 2>/dev/null || true
xcrun simctl bootstatus "$device" >/dev/null
xcrun simctl uninstall "$device" "$bundle_id" 2>/dev/null || true
xcrun simctl uninstall "$device" "com.ron.WidgetFactory.UITests.xctrunner" 2>/dev/null || true

exit "$status"
