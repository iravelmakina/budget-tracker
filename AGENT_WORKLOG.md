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

## 2026-12-14: move into the repo folder and re-verify (Iryna, Claude Code / Claude Opus 5.5)

**Task.** After Documents access was restored, move the scratchpad repo (7 commits) into `budget-tracker` without touching `CLAUDE.md`, `.gitignore` or `.context/`, then commit those two files.

**Checked.**
- The folder held only empty directories from the first attempt, and no `.git`. Copied with `rsync -a` (no `--delete`).
- `git status --short --ignored` showed `!! .context/`. `git ls-files | grep -c '^\.context'` → `0`. No remote.

**Run 5** (CLAUDE.md command from `budget-tracker`): `** TEST FAILED **` again with `Application failed preflight checks` / `Busy`. No unit tests ran.
Cause: each run shuts the iPhone 17 simulator down, and the next run launches the app while SpringBoard is still booting.
Decision: boot the simulator and wait first, with `xcrun simctl bootstatus <udid> -b`. This is documented in README and will go into CI.

**Run 6** (after `xcrun simctl bootstatus … -b` printed `Finished`, same command):
```
Test Suite 'BudgetTrackerTests.xctest' passed ... Executed 26 tests, with 0 failures (0 unexpected)
Test Suite 'BudgetTrackerUITests.xctest' passed ... Executed 2 tests, with 0 failures (0 unexpected)
** TEST SUCCEEDED **
BudgetTracker.app   21   95.29% (546/573)
```

## 2026-12-14: fix commit author email (Iryna, Claude Code / Claude Opus 5.5)

**Problem found.** The first 9 commits, already pushed to `origin/main`, used the machine-wide git email instead of the KSE one. This repo had no local `user.email`. HW4 and HW5 set it per repo.

**Done, approved by Iryna.**
- `git config --local user.email ivelmakina@kse.org.ua`
- Rewrote author and committer on all 9 commits with `git filter-branch --env-filter`, keeping dates and messages.
- Pushed with `git push --force-with-lease origin main`.

**Checked.**
- `git log --format='%an <%ae> | %cn <%ce>'` → `9 Iryna Velmakina <ivelmakina@kse.org.ua> | Iryna Velmakina <ivelmakina@kse.org.ua>`
- `git diff --stat <old head> HEAD` → empty, so the files are unchanged and only the commit metadata differs.
- `git grep -il headway HEAD` → no matches.

All commit hashes changed. Anyone who cloned before this must clone again.

## 2026-12-14: Phase 2, GitHub Actions CI (Iryna, Claude Code / Claude Opus 5.5)

**Task.** A macOS workflow that runs the CLAUDE.md test command with code coverage and prints the coverage report. Based on HW4's workflow (`macos-15`, `Xcode_26.3`, iPhone 17). Branch `infra/ci`, PR into `main`.

**Built.** `.github/workflows/test.yml`:
- Runs on pull requests and on pushes to `main`. A newer push cancels the older run.
- Selects Xcode 26.3, boots the iPhone 17 simulator with `simctl bootstatus -b` (the fix for the local "preflight/Busy" failures), then runs the CLAUDE.md command with `-resultBundlePath`.
- Prints `xccov` coverage to the log and the run summary, and fails below 50% app line coverage.
- Uploads the `.xcresult` when a run fails.

**Note.** HW4's repo shows no Actions runs (`gh run list` → `[]`), so `macos-15` + Xcode 26.3 is untested there. The workflow lists the installed Xcodes and simulators to make a mismatch easy to fix.

**Local check of the workflow steps** (same env and commands, on `infra/ci`):
```
Executed 26 tests, with 0 failures (0 unexpected)
Executed 2 tests, with 0 failures (0 unexpected)
** TEST SUCCEEDED **
0  BudgetTracker.app 21             95.29% (546/573)
App line coverage: 0.95287958115183247 (minimum 0.50)
gate exit=0
```
Run against a missing result bundle, the gate exits 1 as it should. Pass/fail on GitHub is recorded below once the first run finishes.

**CI result on GitHub (added later).** Both runs succeeded on `macos-15` with Xcode 26.3. PR #1: https://github.com/iravelmakina/budget-tracker/actions/runs/49233859497. `main` after the merge: https://github.com/iravelmakina/budget-tracker/actions/runs/49234464132, whose log shows `BudgetTracker.app 21 95.29% (546/573)` and `App line coverage: 0.95287958115183247 (minimum 0.50)`.

## 2026-12-14: artifacts folder (Iryna, Claude Code / Claude Opus 5.5)

**Task.** Back the worklog with evidence. The syllabus asks for "selected exported sessions or artifacts"; HW3 and HW5 treated artifacts as optional. Decision (Iryna): artifacts only, no raw session exports, because those contain private data that would need redacting.

**Done.**
- Ran the README command locally on `infra/artifacts` (same code as `main` at `d9ffa6f`), after `xcrun simctl bootstatus "iPhone 17" -b`. Result: `** TEST SUCCEEDED **`, 26 unit + 2 UI tests, 0 failures.
- `artifacts/xcodebuild-test.txt`: the Test Suite / Test Case / summary lines from that run (57 test-case lines).
- `artifacts/coverage.txt`: `xccov` target and per-file reports from that run, 95.29% (546/573).
- `artifacts/README.md`: what each file is, plus links to the two successful CI runs.

**Checked.** A first scan found one local DerivedData path in `coverage.txt`. I replaced it with `BudgetTracker.app:`. A second scan with `grep -nE "/Users/|temp|headway|sesskey|@|DerivedData" artifacts/*.txt` found nothing.

## 2026-12-14: Phase 1, Core Data (Iryna, Claude Code / Claude Opus 5.5)

**Task.** A Core Data stack with background contexts and main-thread delivery to subscribers. Core Data implementations of the same repository protocols, swapped in through the DI container with no feature code changes. Tests on an in-memory store, including a background save reaching the main-thread publisher. Branch `infra/core-data` from `main` at `ee49ef7`.

**Decisions.**
- The schema is built in code (`CoreDataModel`) rather than an `.xcdatamodeld`: the schema is readable in one file, and there's no XML model to merge-conflict on.
- Records are plain `NSManagedObject`s mapped to the Core structs by key (`CoreDataMapping`), so features never see Core Data types.
- A generic `CoreDataStore` mirrors `InMemoryStore`. Every read and write uses a fresh background context inside `performAndWait` (synchronous, so the `throws` API is unchanged), then publishes the new list on the main thread.
- `AppContainer.makeDefault()` uses SQLite in Application Support, with demo data seeded once (tracked in UserDefaults). Under `-uiTesting` or unit tests it uses an in-memory store, seeded each time. If the store fails to load, it falls back to in-memory repositories.
- `Features/` and `Core/` are unchanged (`git diff --stat main -- BudgetTracker/Features BudgetTracker/Core` is empty). The only other change is the UI test passing `-uiTesting`.

**Run 1** (README command): `** TEST FAILED **`, a compile error in my new tests:
```
CoreDataRepositoryTests.swift:123:57: error: invalid conversion from throwing function of type '@Sendable () throws -> Void' to non-throwing function type '@Sendable @convention(block) () -> Void'
```
Fix: `XCTAssertNoThrow(try …)` inside the GCD closures made them throwing; replaced with `do { try … } catch { XCTFail(…) }`.

**Run 2** (same command, after `simctl bootstatus -b`):
```
Executed 40 tests, with 0 failures (0 unexpected)
Executed 2 tests, with 0 failures (0 unexpected)
** TEST SUCCEEDED **
0  BudgetTracker.app 27             94.92% (878/925)
```
No compiler warnings in project sources. Core Data files: model 100%, mapping 98%, store 97%, repositories 100%, stack 79% (the default store URL and the load-failure branch aren't covered).
Saved as `artifacts/phase1-xcodebuild-test.txt` and `artifacts/phase1-coverage.txt`. A first private-data scan found local source paths in the coverage file; I stripped them, and the second scan was clean.

**Manual check on the simulator** (the on-device SQLite path isn't covered by tests): installed the built app on iPhone 17, launched it, terminated it, launched it again, and read the store with `sqlite3`:
```
launch 1: transactions=10 categories=5
launch 2: transactions=10 categories=5
```
The data persists, and the demo data isn't seeded twice.

**Not done.** Not pushed; waiting for review. CI on this branch has not run yet.

## 2026-12-14: Phase 3, Settings (Iryna, Claude Code / Claude Opus 5.5)

**Task.** A Settings screen with the base currency and "Clear all data" behind a confirmation. Currency rates through an API were skipped for time, as the plan allowed. Branch `infra/settings` from `main` at `c62409c`. The same branch also renames the Categories owner from "gangstapie" to Kristina (README, Categories NOTES, two comments), at Iryna's request.

**Decisions.**
- **Core contract:** one new protocol, `SettingsRepository`. It's additive and changes no existing model or protocol, but it needs announcing in the team chat. It lives in Core because Transactions and Analytics will read the base currency.
- **Storage:** the base currency is stored in UserDefaults (a small preference, not a record). Tests and `-uiTesting` use `InMemorySettingsRepository`, so a test picking EUR can't change the real setting.
- **Alert:** the confirmation alert is in the view controller, since it's a question about this screen rather than navigation. The currency picker opens through `AppCoordinator`, using closures with `[weak self, weak navigationController]`.
- **Deletion order:** `clearAllData()` deletes transactions before categories; a failure is shown in an alert and keeps the categories.

**Run** (README command, after `simctl bootstatus -b`), passing on the first run:
```
Executed 51 tests, with 0 failures (0 unexpected)
Executed 5 tests, with 0 failures (0 unexpected)
** TEST SUCCEEDED **
0  BudgetTracker.app 31             94.45% (1090/1154)
```
No compiler warnings in project sources. Fixed before the run: a SourceKit warning that `supportedCodes` (main-actor static) was used as a default argument, now `nonisolated static let`.
New Settings files: view models 96–100%, view controllers 86–90%, repositories 100%.

**Checked by hand on the simulator:** launched the built app and opened Settings. The screenshot is `artifacts/phase3-settings-screen.png`: base currency UAH with a disclosure arrow, "Stored: 10 transactions, 5 categories", and a red "Clear all data" row with a footer.
Artifacts `phase3-xcodebuild-test.txt` and `phase3-coverage.txt` were scanned for private data: clean.

**Not done.** Not pushed; waiting for review. The currency rates API was not built.
