# WidgetFactory

[![CI](https://github.com/Al-ImranRony/WidgetFactory/actions/workflows/ci.yml/badge.svg)](https://github.com/Al-ImranRony/WidgetFactory/actions/workflows/ci.yml)
![Swift 6](https://img.shields.io/badge/Swift-6-orange)
![iOS 18+](https://img.shields.io/badge/iOS-18%2B-blue)

A local-first task manager for iPhone, built to find out how much a widget can do. Tick tasks off from the Home Screen, watch the day's progress on the Lock Screen, run a focus timer in the Dynamic Island and add tasks with Siri, all on one SwiftData store shared between the app and its widget extension.

<p>
  <img src="docs/screenshots/home.png" width="24%" alt="Home screen with today's progress, smart lists and custom lists">
  <img src="docs/screenshots/widgets.png" width="24%" alt="Home Screen with the Tasks widget and the progress ring widget">
  <img src="docs/screenshots/dynamic-island.png" width="24%" alt="A focus session expanded in the Dynamic Island with Done and End buttons">
  <img src="docs/screenshots/do-today.png" width="24%" alt="The Do Today list with overdue, today and completed sections">
</p>
<p>
  <img src="docs/screenshots/task-editor.png" width="24%" alt="Editing a task: due date, reminder, priority, star and list">
  <img src="docs/screenshots/focus.png" width="24%" alt="A running focus session with a countdown ring">
  <img src="docs/screenshots/insights.png" width="24%" alt="Insights: today's progress, streak and a seven-day chart">
  <img src="docs/screenshots/home-dark.png" width="24%" alt="Home screen in dark mode">
</p>

## What it does

**Tasks and lists**

- Create, edit, complete, star, prioritise, schedule and delete tasks. Everything is stored on the device.
- Five smart lists with live counts: *Do Today* (due today or overdue), *Starred*, *Scheduled*, *Reminders* and *Tasks*.
- Your own lists, each with a name, a symbol and a colour.
- List screens grouped into Overdue, Today, Upcoming and Someday, with search, five sort orders, swipe actions and a quick-add field.

**Widgets**

- **Tasks widget** in three sizes. Long-press to choose which list it shows. The check boxes work in place: tapping one completes the task without opening the app. Tapping a title opens that task.
- **Progress widget** as a Home Screen ring and as circular, rectangular and inline Lock Screen widgets.
- **Control Center button** that opens the app on the new-task sheet.

**Focus sessions**

- Start a timer on any task. It runs as a Live Activity on the Lock Screen and in the Dynamic Island, with *Done* and *End* buttons that work without bringing the app forward.
- Time spent is added to the task and to the totals on the Insights screen.

**Reminders, Siri and Shortcuts**

- Reminders arrive as local notifications with *Mark Done* and *Snooze 1 Hour* actions.
- Three App Shortcuts need no setup: "Add a task in WidgetFactory", "Complete a task in WidgetFactory" and "Open Do Today in WidgetFactory".

**Insights**

- Today's progress, the current streak, time focused and a seven-day completion chart.

## How it is built

```mermaid
flowchart TB
    subgraph app["WidgetFactory · app"]
        views["SwiftUI views<br/>read with @Query"]
        model["AppModel<br/>the one write path"]
        services["Reminders · Focus sessions<br/>behind protocols"]
    end
    subgraph ext["WidgetFactoryWidget · extension"]
        widgets["Tasks widget · Progress widget<br/>Live Activity · Control"]
    end
    subgraph shared["Shared · compiled into both"]
        intents["App Intents<br/>SetTodoCompletedIntent · EndFocusIntent · …"]
    end
    subgraph core["WidgetFactoryCore · Swift package"]
        repo["TodoRepository"]
        logic["Smart lists · sorting · statistics<br/>deep links · API client"]
        store[("SwiftData store<br/>in the App Group")]
    end
    views --> model --> repo
    model --> services
    widgets --> intents --> repo
    widgets --> repo
    repo --> logic
    repo --> store
```

| Piece | Role |
| --- | --- |
| `Packages/WidgetFactoryCore` | Models, the repository and every rule that can be written as a pure function. No UIKit, no WidgetKit. Its tests run on the Mac with `swift test`. |
| `WidgetFactory` | The app: SwiftUI screens, `AppModel`, reminders and focus sessions. |
| `WidgetFactoryWidget` | The extension: two widgets, the Live Activity and the Control Center button. |
| `Shared` | App Intents and the Live Activity attributes, compiled into both targets because the system decides which process runs an intent. |

### Decisions worth reading the code for

**One store, two processes.** The app and the widget extension open the same SwiftData file through an App Group. When a widget ticks a task while the app is suspended, the app's context still holds the objects it fetched earlier, with their old values. The extension therefore leaves a change token in the group's `UserDefaults`; when the app becomes active and sees a new token, it swaps in a fresh `ModelContext` and every query re-reads through it ([`AppModel.refreshIfStoreChangedExternally`](WidgetFactory/App/AppModel.swift)). The swap waits while an editor is open, so nothing being typed is lost. The same problem exists in reverse, so intents running inside the extension always use a new context ([`TodoStore.operationContext`](Packages/WidgetFactoryCore/Sources/WidgetFactoryCore/Store/TodoStore.swift)).

**A check box says where to go, not "flip".** The widget's button carries the state the task should move to. A second tap that lands before the widget has redrawn asks for the same state again and changes nothing, instead of undoing the first ([`SetTodoCompletedIntent`](Shared/Intents/SetTodoCompletedIntent.swift)).

**One definition of "today".** Whether a task belongs in *Do Today* is decided in one place, [`SmartList.contains`](Packages/WidgetFactoryCore/Sources/WidgetFactoryCore/Lists/SmartList.swift), and used by the home screen, the list screen, both widgets and the App Intents. The midnight boundaries are pinned by tests.

**The day rolls over without a reload.** A widget timeline carries two entries: one for now and one computed for the next midnight, so *Do Today* is correct at 00:00 even if nothing was edited.

**Models never leave their context's actor.** SwiftData models stay on the context that fetched them. Widget timeline entries carry `TodoSnapshot` values and intents return entities, which is what lets the project build in Swift 6 language mode with complete concurrency checking and no warnings.

**Late work stands down.** Scheduling a notification waits for the permission check, so it can finish after the task has been completed or deleted. Each request takes a token and checks it is still the latest before acting ([`SupersedingTokens`](Packages/WidgetFactoryCore/Sources/WidgetFactoryCore/Support/Scheduling.swift)).

**Typed deep links.** Widgets, notifications and intents build `widgetfactory://` URLs only through [`DeepLink`](Packages/WidgetFactoryCore/Sources/WidgetFactoryCore/Support/DeepLink.swift). A link to something that has since been deleted is ignored rather than opening an empty screen.

**Services behind protocols.** `AppModel` talks to `ReminderScheduling` and `FocusActivityPresenting`, so its tests check that completing a task reconciles its reminder, or that ending a session credits the time, without a permission prompt or a real Live Activity.

## Tests

| Suite | What it covers | How to run |
| --- | --- | --- |
| Core package, 97 tests | Smart lists, sorting, grouping, statistics, repository, deep links, drafts, API client | `swift test` in `Packages/WidgetFactoryCore` |
| App, 48 tests | `AppModel`, routing, focus sessions, reminder reconciliation, the cross-process refresh, the App Intents | Scheme `WidgetFactory`, target `WidgetFactoryTests` |
| UI, 7 tests | Add, complete, quick-add, make a list, validation, deep links, and a tour of every screen | Scheme `WidgetFactory`, target `WidgetFactoryUITests` |
| Widget end-to-end, 1 test | Adds the widgets to the Home Screen, ticks a task in the widget, checks the app; then finishes a focus session from the Dynamic Island | `Scripts/widget-e2e.sh` |

Core and app tests are written with Swift Testing; UI tests with XCTest.

```bash
cd Packages/WidgetFactoryCore && swift test
```

```bash
xcodebuild test -project WidgetFactory.xcodeproj -scheme WidgetFactory -destination 'platform=iOS Simulator,name=iPhone 17'
```

The widget end-to-end test drives SpringBoard's own UI, which changes between iOS versions, so it skips itself unless the script asks for it. It was last run on the iOS 27.0 simulator.

CI runs the core tests, builds the app and the extension, and runs the app tests on every push and pull request.

## Running it

Requirements: Xcode 26 or later, iOS 18 or later.

1. Clone the repository and open `WidgetFactory.xcodeproj`.
2. Choose the `WidgetFactory` scheme and an iPhone simulator, then run.
3. To start with sample data, add `-seedSampleData` to the scheme's launch arguments, or use *Settings → Import Sample Tasks* in the app.

**On a device** the App Group has to belong to your team. In `project.yml` set `DEVELOPMENT_TEAM` to your Team ID and, if the group name is taken, change `group.com.ron.WidgetFactory` there and in `TodoStore.appGroupID`. Then run `xcodegen generate`. Without a valid App Group the app still works, on a private store, but the widgets cannot see its data.

### Launch arguments

| Argument | Effect |
| --- | --- |
| `-seedSampleData` | Fills an empty store with sample lists and tasks. |
| `-inMemoryStore` | Starts on an empty store that is discarded on exit. |
| `-skipSplash` | Goes straight to the home screen. |

### Deep links

| URL | Opens |
| --- | --- |
| `widgetfactory://new` | The new-task sheet |
| `widgetfactory://item/<uuid>` | A task |
| `widgetfactory://focus/<uuid>` | A task's focus session |
| `widgetfactory://list/smart/<today\|starred\|scheduled\|reminders\|all>` | A smart list |
| `widgetfactory://list/custom/<uuid>` | One of your lists |

## Project layout

```
project.yml                  XcodeGen definition of the project
WidgetFactory.xcodeproj      Generated from project.yml and committed
Packages/WidgetFactoryCore   Models, repository, logic and their tests
WidgetFactory/               App: App/, Features/, Services/, Intents/, DesignSystem/
WidgetFactoryWidget/         Widgets, Live Activity, Control Center button
Shared/                      Intents and types compiled into both targets
WidgetFactoryTests/          App-level unit tests
WidgetFactoryUITests/        UI tests
Scripts/                     App icon generator, screenshot and end-to-end scripts
docs/                        Design notes and screenshots
```

The project file is generated with [XcodeGen](https://github.com/yonaskolb/XcodeGen). After adding a folder or changing `project.yml`, run `xcodegen generate` and commit the result.

## Limits

- **Not included:** iCloud sync, sharing, recurring tasks, sub-tasks, an iPad-specific layout and languages other than English. The design notes in [`docs/plans`](docs/plans/2026-12-25-version-2.0.md) explain why.
- **A reminder can outlive its task for a while.** Only the app can cancel its own notifications. If a task with a reminder is completed from the widget, the reminder is cancelled the next time the app is opened, not at the moment of the tap.
- **Due days follow the time zone they were set in.** A due day is stored as the instant that day began where it was chosen, so after travelling west a task can show as due a day early.
- **Statistics are worked out from completed tasks.** Deleting completed tasks also resets the streak, the chart and time focused; the app says so before it does.
- **Siri phrases are declared but untested by voice.** The App Shortcuts' intents are covered by unit tests and their phrases compile into the app's metadata; they have not been spoken to Siri on a device.

## Credits

Sample tasks come from [dummyjson.com](https://dummyjson.com). The app's name is set in Baloo Bhai by [Ek Type](https://github.com/EkType/Baloo), licensed under the SIL Open Font License.

## Licence

The code is released under the [MIT License](LICENSE). The Baloo Bhai font keeps its own SIL Open Font License.
