# Changelog

## 2.0.0 — 2026-12-25

The app goes from a static prototype to a working task manager. Version 1 had a home screen of fixed rows, a task screen that could not be reached, a read-only widget whose links did not open the app, and no persistence or tests.

### Added

- Local storage with SwiftData, shared between the app and the widget extension through an App Group.
- Creating, editing, completing, starring, prioritising, scheduling and deleting tasks.
- Smart lists with live counts (Do Today, Starred, Scheduled, Reminders, Tasks) and user-made lists with a symbol and a colour.
- List screens with Overdue / Today / Upcoming / Someday sections, search, sorting, swipe actions and quick-add.
- Interactive Tasks widget in three sizes with a configurable list and check boxes that work in place.
- Progress widget for the Home Screen and the Lock Screen.
- Focus sessions with a Live Activity on the Lock Screen and in the Dynamic Island.
- Control Center button for a new task.
- Reminders as local notifications with Mark Done and Snooze actions.
- App Shortcuts for adding a task, completing a task and opening a list.
- Insights screen with a seven-day chart, streak and time focused.
- App icon.
- Unit tests for the core package and the app model, UI tests, and a CI workflow.

### Changed

- Minimum iOS version is 18.0 (was 15.0 for the app and 16.2 for the widget).
- Swift 6 language mode with complete concurrency checking.
- The Xcode project is generated from `project.yml` with XcodeGen.
- The widget folder is `WidgetFactoryWidget` (was `WidgetFactory Widget`).
- Tasks from dummyjson.com are now an optional sample import instead of the app's only data, and the request no longer blocks a thread or hides its errors.
- Deep links use the form documented in the README. Version 1's `widgetfactory://todo/<number>` links are ignored.

### Fixed

- The widget's deep link was misspelled (`widge tfactory://`) and never opened the app.
- Lock Screen gauges showed a constant 70%.
- The Live Activity was Xcode's unmodified template.
