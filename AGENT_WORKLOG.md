# Agent worklog

Every AI-assisted task: who ran it, the task, what was reviewed, the decision, and the exact command with its real result.

## 2026-12-14: Phase 0 skeleton (Iryna, Claude Code / Claude Opus 5.5)

**Task.** Unblock the team: an Xcode project (UIKit, no storyboards, iOS 17+) with unit and UI test targets; the layers from CLAUDE.md; Core models and repository protocols with Combine change publishers; in-memory repositories with seed data; an AppCoordinator tab bar with DI and no singletons; docs and unit tests.

**Plan reviewed by Iryna before building.** Key decisions:
- Xcode synchronized folders rather than XcodeGen: adding a file doesn't touch `project.pbxproj`, and nothing extra has to be installed.
- Swift 5 language mode, with `@MainActor` written explicitly on view models, coordinator and factory.
- Repository CRUD is synchronous and `throws`. `changes` replays the full list and delivers on the main thread.

**Built.**
- `App/` (AppDelegate, SceneDelegate, AppContainer, ScreenFactory, AppCoordinator with one example route)
- `Core/` (Transaction, Category, RepositoryError, the two protocols)
- `Data/` (generic `InMemoryStore` with NSLock, two repositories, SeedData)
- `DesignSystem/` (`UIColor(hex:)`, Spacing, PlaceholderView)
- 4 placeholder features, 26 unit tests, 2 UI tests

**Environment note.** Midway through, macOS stopped this session from reading `~/Documents/KSE/Apple Development` ("Operation not permitted"). The project was built and tested in the session scratchpad, then copied into the repo.

**Run 1** (the CLAUDE.md command, plus `-derivedDataPath`/`-resultBundlePath` to keep artifacts out of the repo):
```
xcodebuild -project BudgetTracker.xcodeproj -scheme BudgetTracker -destination 'platform=iOS Simulator,name=iPhone 17' -enableCodeCoverage YES test
```
Result: `** TEST FAILED **`, 26 unit tests with 1 failure, 2 UI tests passed.
```
AppCoordinatorTests.swift:33: error: -[BudgetTrackerTests.AppCoordinatorTests testScreensAreDeallocatedWhenTheWindowIsTornDown] : XCTAssertNil failed: "<UITabBarController: 0x103687200>"
```
Decision (revised): this isn't a cycle in our code. UIKit still references a key window and releases view controllers on a later run-loop pass. The test now hides the window, clears the root, and runs the run loop for 0.1 s before asserting.

**Runs 2–3.** The simulator test clone refused to launch the app:
```
Simulator device failed to launch ua.kse.BudgetTracker. ... reason: Busy ("Application failed preflight checks")
```
No tests ran. The cause was a stale test clone, not the code. Fix: `xcrun simctl --set ~/Library/Developer/XCTestDevices delete <clone id>`, then rerun.

**Run 4** (same command):
```
Test Suite 'BudgetTrackerTests.xctest' passed ... Executed 26 tests, with 0 failures (0 unexpected)
Test Suite 'BudgetTrackerUITests.xctest' passed ... Executed 2 tests, with 0 failures (0 unexpected)
** TEST SUCCEEDED **
```
Coverage: `xcrun xccov view --report --only-targets` → `BudgetTracker.app 21 files 95.29% (546/573)`. No compiler warnings in project sources.

**Not verified yet.** CI (Phase 2). How the app looks in the simulator beyond what the UI tests assert.
