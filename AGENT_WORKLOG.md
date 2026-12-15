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

**Not verified yet.** CI (Phase 2). How the app looks in the simulator beyond what the UI tests assert. *(Later: CI added in PR #1 and green on every merge since; see the CI entry and "Review fixes".)*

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
- A search of all tracked files for the old email's domain → no matches. *(Reworded on 2026-12-14: this line first quoted the search term, which put the employer's name in the repo; see the "Review fixes" entry.)*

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
- `artifacts/xcodebuild-test.txt`: the Test Suite / Test Case / summary lines from that run (56 test-case lines; first written as 57, corrected in the "Review fixes" entry).
- `artifacts/coverage.txt`: `xccov` target and per-file reports from that run, 95.29% (546/573).
- `artifacts/README.md`: what each file is, plus links to the two successful CI runs.

**Checked.** A first scan found one local DerivedData path in `coverage.txt`. I replaced it with `BudgetTracker.app:`. A second scan for local paths, the old email domain, Moodle session keys, `@` and `DerivedData` in `artifacts/*.txt` found nothing. *(Reworded later: the logged command named the employer.)*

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

**Not done.** Not pushed; waiting for review. CI on this branch has not run yet. *(Later: pushed as PR #3 and merged; CI on `main` at `c62409c` passed, 40 + 2 tests, 94.92%.)*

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

**Not done.** Not pushed; waiting for review. The currency rates API was not built. *(Later: pushed as PR #4 and merged after its required check passed; CI on `main` at `983c481` passed.)*

## 2026-12-14: independent review and fixes (Iryna, Claude Code / Claude Opus 5.5)

**Task.** Iryna asked for several independent reviewers that use only course resources, to find gaps, errors and weak decisions across the repo. Then: fix the verified findings in the infrastructure owner's scope, on branch `infra/review-fixes`.

**Review.**
- Five read-only reviewer agents ran in parallel, with no shell, no network and no edit tools. Each attacked one claim: course compliance, architecture, memory and concurrency, tests, and UI/HIG plus docs accuracy.
- Each could use only this repo and the course materials (syllabus, final-project task, slides, lecture transcripts), and had to cite a course source for every expectation.
- I checked every finding against the code before acting on it. Rejected or corrected:
  - "CI never produced the coverage": the reviewer read stale lines in this log. CI on `main` shows 94.92% for `c62409c`.
  - The seed colours: true, but they belong to the design-system owner.
  - The "1 transactions" grammar: it's in placeholders that their owners will replace.

**Fixed (verified findings).**
- **Core Data write race.** `CoreDataStore.insert` checked for the id and then inserted it, in separate contexts, with no lock. Writes are now serialized by `writeLock`, the same model as `InMemoryStore`. New test: 20 threads add the same transaction, giving exactly 1 stored row and 19 `duplicateID` errors.
- **Settings delivery.** `UserDefaultsSettingsRepository` could deliver an older currency after a newer one. `InMemorySettingsRepository` sent on the caller's thread. Both now send on main and read the value at send time. New tests cover the ordering and main-thread delivery.
- **`RepositoryError` is now `LocalizedError`**, so users see readable messages ("Storage error: disk full").
- **Settings screen.**
  - The footer no longer promises a currency feature that doesn't exist.
  - Every row sets its accessibility traits, label and value, so nothing carries over when cells are reused, and VoiceOver reads each value once.
  - Rows that do nothing don't highlight, including "Clear" when there is nothing to clear.
- **Deallocation tests that could not fail, rewritten.**
  - The coordinator test now checks that the coordinator, the tab bar, all four navigation controllers and all four root screens (with their views loaded) are freed.
  - The Core Data test now checks that the store is freed while a "send on main" update is still queued.
- **Other tests.**
  - The Decimal seed test now uses 830.20, which a `Double` can't hold exactly.
  - The "clear empties every screen" UI test now checks all three data tabs.
  - New UI test: the disabled Clear row opens no alert.
- **Comments and docs.**
  - Comments no longer overstate main-thread delivery: the value sent on subscribe arrives on the subscribing thread.
  - README (contract, layering, storage, Xcode versions, "no singletons" wording), CLAUDE.md (layering) and PLAN (merged phases) are corrected.
  - This log: the employer's name is removed from two earlier lines; "57" is corrected to 56; the stale "not pushed / not run" lines are annotated with what happened later. The name is still in the history of commits `31fe8f8` and `f3953c1`. Rewriting `main` would need a force push, which the `protect-main` ruleset blocks by design, so the history is left as is.
- **Course materials (local `.context/`, not committed).** I had put a team-written section inside `slides_2_2_deadlocks.md`. It now lives in `team_notes.md`, labelled as not course material.

**Proving the new tests can fail.** Each target was broken on purpose and the test run, then the file was restored:
- Strong `navigationController` in the Transactions route: `not deallocated: ["UINavigationController", "TransactionsViewController"]`.
- Strong `self` in the Settings route: `a route closure holds the coordinator strongly`.
- Strong `self` in `TransactionsViewController`'s sink: `not deallocated: ["TransactionsViewController"]`.
- Write lock removed (a new lock per write): the same-id test failed 3 runs out of 3, with **12** copies of one transaction saved instead of 1.
- Strong `self` in the store's queued main-thread send: `the queued main-thread update keeps the store alive`.

**Mistakes on the way, fixed before the final run.**
- My first version of the coordinator test kept the window alive outside the autorelease pool, so UIKit kept every view controller and the test failed for the wrong reason.
- I gave the "Stored" row the `.staticText` trait, which made XCUITest stop seeing it as a cell (3 UI tests failed).
- I first wrote the ordering tests with `DispatchQueue.global().sync`, which may run the block on main and so test nothing. They now use a real background thread.

**Run** (README command, after `simctl bootstatus -b`):
```
Executed 55 tests, with 0 failures (0 unexpected)
Executed 6 tests, with 0 failures (0 unexpected)
** TEST SUCCEEDED **
0  BudgetTracker.app 32             94.75% (1156/1220)
```
Saved as `artifacts/review-fixes-xcodebuild-test.txt` and `artifacts/review-fixes-coverage.txt`; the private-data scan found nothing.

**Not done, for the team.**
- The work-distribution report (required by the task).
- Teammates' own AI-use entries in this log.
- Feature owners must update the placeholder-based tests in the same PR that replaces each placeholder.
- Whether to split `AppCoordinator` into per-feature coordinators (suggested in the 23 Nov lecture; one coordinator plus a factory was shown on 25 Nov).
- VoiceOver output was not checked with Accessibility Inspector.

## 2026-12-14: per-feature coordinators (Iryna, Claude Code / Claude Opus 5.5)

**Task.** The architecture reviewer found that `AppCoordinator` and `ScreenFactory` held every feature's screens and routes, and the README told all four owners to edit those two files. The 23 Nov lecture recommends "as many coordinators as we have… features", with the main coordinator "just switching between those subcoordinators". Iryna left the decision to the agent. Decision: split now, because GitHub showed no teammate branches or PRs yet, so nothing had to be moved, and tonight three owners would otherwise edit the same two files. Branch `infra/feature-coordinators`, stacked on `infra/review-fixes` (PR #5).

**Done.**
- `Features/<Name>/<Name>Coordinator.swift` for Transactions, Categories, Analytics and Settings. Each one gets its navigation controller and only the `Core` protocols it needs through `init`, builds its own screens, and handles its routes with `[weak self]`.
- `AppCoordinator` now only builds the tab bar, creates and starts the four coordinators, and keeps them alive; nothing points back to it. `ScreenFactory` is removed. `SceneDelegate` passes the container.
- Route methods `showAddTransaction()` and `showCurrencyPicker()` are internal so they can be unit-tested. The new `FeatureCoordinatorTests` cover each start screen, the add-transaction push, and the picker (choose EUR → saved → back on Settings).
- README ("How to add a screen" now says to edit only your own coordinator), PLAN and Settings NOTES are updated.

**Proving the deallocation test still catches leaks.** I made the Transactions route capture `self` strongly; the test failed with `not deallocated: ["UINavigationController", "TransactionsViewController"]`. The file was then restored.

**Run** (README command, after `simctl bootstatus -b`):
```
Executed 58 tests, with 0 failures (0 unexpected)
Executed 6 tests, with 0 failures (0 unexpected)
** TEST SUCCEEDED **
0  BudgetTracker.app 35             94.85% (1179/1243)
```
All five coordinator files: 100% line coverage. The UI tests are unchanged and still pass, so the app behaves the same.

**Not done.** Teammates need to know about the new "How to add a screen" before they start; Iryna to post it in the team chat. Merge order: PR #5 first, then this branch.

## 2026-12-14: flaky deallocation test (Iryna, Claude Code / Claude Opus 5.5)

**Task.** Kiril reported that `CoreDataRepositoryTests.testStoreIsReleasedWhileItsMainThreadUpdateIsStillQueued` may be flaky. Branch `fix/flaky-dealloc-test` from `main`.

**Cause.** The test inserts on a background block while main waits on a `DispatchGroup`. That block captured `store` strongly. `group.leave()` wakes main before GCD frees the block, so main could reach `XCTAssertNil(weakStore)` while the block still held the store. A race in the test, not a leak in `CoreDataStore` (its `publish()` already uses `[weak self]`).

**Done.** Test only: the background block captures `store` weakly (main keeps it alive during the insert) and asserts it is still there, so the test cannot pass by skipping the insert.

**Runs.**
```
main (1c28810), -test-iterations 200:   195 passed, 5 failed (XCTAssertNil at line 249)
this branch,    -test-iterations 200:   200 passed, 0 failed
this branch + strong self in publish(), -test-iterations 20: 0 passed, 20 failed (the test still catches the leak; file restored)
README command: ** TEST SUCCEEDED **, 64 tests, 0 failures
```

**Not done.** Not pushed; Iryna opens the PR.

## 2026-12-14: Analytics dashboard and charts (Kiril, Claude Code / Claude Opus 5.5)

**Task.** The Analytics part of the team split: a monthly dashboard (income, expenses, balance, month switcher), a pie chart by category and a bar chart by month, aggregation off the main thread, and tests for the aggregation (sums, month boundaries, empty data, comparison with the previous month). Rules from Kiril: no comments in code, UIKit only, no Swift Charts, only the Analytics part unless something else is needed, local commits only. Branch `analytics/dashboard` from `main` (`1c28810`).

**Decisions (agreed with Kiril before coding).**
- Only base-currency transactions are counted; others are reported as "N records in other currencies are not counted". There were no exchange rates in `main`.
- Charts are drawn with `CAShapeLayer`, not DGCharts, so no SPM or project change for a library.
- The screens first followed Kiril's reference board ("Lime Tech"). After seeing the Transactions screens (PR #9), Kiril asked for one style across the app, so Analytics was moved to the system style Transactions uses (grouped background, large title, system fonts, monospaced money, `systemGreen` income, category colors and icons), and the app icon was redrawn to match.

**Done.**
- `AnalyticsService` (pure, `Decimal`), `AnalyticsContentBuilder`, `AnalyticsDashboardViewModel`: `CombineLatest4` → `receive(on:)` an injected serial queue → aggregation → `receive(on: .main)`, `[weak self]` in sinks.
- Dashboard and Trends screens, `DonutChartView` and `BarChartView` on `CAShapeLayer` (animated, skipped with Reduce Motion, VoiceOver labels, Dynamic Type, dark mode). Trends is pushed only by `AnalyticsCoordinator`.
- `origin/main` (PR #7) merged into the branch; the only conflict was this log, both entries kept.
- Outside the Analytics folder, each needed for the feature: one line in `AppCoordinator` (passes `settingsRepository`); the placeholder checks in `FeatureViewModelTests`, `FeatureCoordinatorTests`, `TabNavigationUITests` and `SettingsUITests` now look at the new screen (README rule 6); an app icon (`Assets.xcassets`, `ASSETCATALOG_COMPILER_APPICON_NAME` in the project), asked for by Kiril.
- Tests: `AnalyticsServiceTests` (11), `AnalyticsContentBuilderTests` (9), `AnalyticsDashboardViewModelTests` (7), `AnalyticsChartViewsTests` (9), `AnalyticsCoordinatorTests` (4), `AnalyticsUITests` (2).

**Problems found on the way.**
- A view model test first failed by a race in the test itself (it checked the state between two inserts); the wait condition was fixed.
- With `[weak self]` removed from the view model's sink, `testViewModelIsDeallocatedWhileRepositoriesLive` failed with `XCTAssertNil failed: "BudgetTracker.AnalyticsDashboardViewModel"`, so the test catches a leak. The file was restored.
- On the simulator the "0" label of the bar chart overlapped the December bar; it was removed. Months without income showed a green "+0.00"; zero is now plain and grey.
- After the restyle, a full run failed twice: `CoreDataRepositoryTests.testStoreIsReleasedWhileItsMainThreadUpdateIsStillQueued` (the flaky test fixed in PR #7, not yet on this branch, so `main` was merged), and `AnalyticsUITests.testSwitchingMonthAndOpeningTrends`, which tapped Trends while the list could still be scrolling; it now waits until the button is hittable.

**Run** (CLAUDE.md command, iPhone 17 simulator, final state of the branch):
```
Executed 97 tests, with 0 failures (0 unexpected)
Executed 8 tests, with 0 failures (0 unexpected)
** TEST SUCCEEDED **
0  BudgetTracker.app 42             95.19% (2553/2682)
```
The screens were also checked by hand on the simulator in light and dark mode next to Settings (month switch, Trends, icon on the home screen). CI has not run: the branch is not pushed.

**Reviewed.** Kiril reviewed each stage before the next one and approved the commits `6773f3f`, `60b03ee`, `10b1a75`, `986024c`, `ec85128`, `dd63832` and `d74a140` (the restyle), checked the screens on the simulator, and asked for the branch to be pushed.

**Зміни автора:** …

**Not done.**
- Converting other currencies once exchange rates (PR #8) are in `main`.
- Tell the team about the shared changes: the `settingsRepository` line in `AppCoordinator` (Iryna) and the app icon setting in the project file.

## 2026-12-14: Categories and budgets, notifications, design system (Kristina, Claude Code / Claude Opus 5.5)

**Task.** Kristina's part of the task: a category list (CRUD, icon and colour choice) and a monthly limit screen with a progress bar; remaining, percentage used and overspending; local notifications at 80% and 100% of a limit, scheduled asynchronously with `UNUserNotificationCenter`; tests for the budget maths and its edge cases (zero limit, overspending, new month) and for the notification trigger with a mock; the shared design system (colours, fonts, reusable components, Dark Mode, Dynamic Type). Branch `feature/categories`, not committed or pushed (Kristina's instruction).

**Built.** Details and decisions are in `Features/Categories/NOTES.md`.
- `DesignSystem/`: `Palette`, `Typography`, `CornerRadius` and more `Spacing`, `CategoryIconView`, `BudgetProgressView`, `CardView`.
- `Features/Categories/`: `BudgetCalculator` / `BudgetStatus`, `BudgetSummary`, `MoneyText`, `BudgetAlertMonitor`, `BudgetNotifications` (protocol, real scheduler, no-op), three view models, three view controllers, the cell, and the coordinator.
- `App/` (Iryna's area, two small wiring changes, listed in NOTES for her review): `AppContainer.budgetNotifier`; `AppCoordinator` passes more dependencies to `CategoriesCoordinator`. `Core` is unchanged.
- Tests: `BudgetCalculatorTests`, `BudgetNotificationTests` (monitor with a mock notifier; scheduler with a mock center), `CategoriesViewModelTests`, `CategoriesCoordinatorTests`, `DesignSystemTests`, `CategoriesUITests` (5 flows). `FeatureViewModelTests` and `FeatureCoordinatorTests` were updated for the new initializers. The existing UI tests pass unchanged: `categories.summary` keeps its identifier and text.

**Mistakes on the way, found by tests or screenshots and fixed.**
- Amounts showed as "$1,250.5". Now an amount has either no cents or both digits.
- `@Published` sends before the value changes. The list's cell provider read `viewModel.rows`, so a new category appeared as an empty row and the amounts lagged one update behind (3 UI tests failed). The form's grids had the same problem. The view controllers now use the values their sinks receive.
- At accessibility text sizes, the icon took the width and "Entertainment" broke mid-word (seen in a screenshot). The row now stacks the icon above the text.

**Proving the new tests can fail.** Each target was broken on purpose and the test run, then the file was restored:
- Cells reading `viewModel.rows` again: `testListCellsShowTheNewestDataRightAway` failed. Its first version passed even then, because the table wasn't on screen yet; it now lays out the window first.
- Strong `self` in the monitor's sink: `testMonitorIsDeallocatedWhileRepositoriesLive` failed.
- No launch baseline: `testBudgetsAlreadyOverAtLaunchDontNotify` failed.
- `DateInterval.contains`, which includes the next month's first instant: `testNewMonthStartsFromZero` failed (5100 instead of 5000).

**Run** (README command, after `simctl bootstatus -b`, plus `-derivedDataPath`/`-resultBundlePath` in the session scratchpad):
```
Executed 130 tests, with 0 failures (0 unexpected)
Executed 11 tests, with 0 failures (0 unexpected)
** TEST SUCCEEDED **
0  BudgetTracker.app 50             91.59% (2789/3045)
```
No compiler warnings in project sources.

**Merging `main` (Transactions, PR #9), 2026-12-15.** Git found no conflicts, but the merged app didn't build: Transactions had its own `Features/Transactions/Shared/CategoryIconView.swift`, a second class with the design-system view's name (`Multiple commands produce …/CategoryIconView.stringsdata`). Kristina decided to keep the design-system view and remove the Transactions copy. The design-system view gained `configure(iconName:colorHex:)` with optional values, the same API, so `TransactionCell` is unchanged. Tested first on a throwaway merge in a temporary worktree, then on the branch:
```
Executed 189 tests, with 0 failures (0 unexpected)
Executed 17 tests, with 0 failures (0 unexpected)
** TEST SUCCEEDED **
0  BudgetTracker.app ... 91.15% (4285/4701)
```
The only compiler warning is in `BudgetTrackerTests/Transactions/Support/MockTransactionRepository.swift:41` (Kseniia's file, left as is). Saved as `artifacts/categories-xcodebuild-test.txt` and `artifacts/categories-coverage.txt`, with 4 simulator screenshots (light, dark, accessibility text size).

**Open PRs.** These conflicts are for whoever merges second:
- #8 (currency rates): `AppContainer` (keep both `budgetNotifier` and `exchangeRateService`), the README structure line, and this log (keep both entries).
- #10 (analytics): this log only. Its branch also contains the Transactions copy of `CategoryIconView`; merging `main` after this PR removes it.

**Not verified.**
- A real notification banner on a device or simulator. The scheduler is tested only against a mock center.
- VoiceOver with Accessibility Inspector.
- CI: see the PR's checks.

## 2026-12-15: exchange rates (Iryna, Claude Code / Claude Opus 5.5)

**Task.** Currency rates through an API (URLSession + Combine, cache, tests with a mocked `URLProtocol`) were in the infrastructure task but skipped for time in Phase 3. Iryna asked for them before the presentation. Branch `infra/currency-rates`, stacked on `fix/flaky-dealloc-test` so its CI does not hit that flaky test.

**Decision: NBU API.** `bank.gov.ua/NBUStatService/v1/statdirectory/exchange?json` is public, needs no key and has every rate against UAH, the app's default currency (Frankfurter/ECB has no UAH). One request was made to check the real format: `{"cc":"USD","rate":45.3354,"exchangedate":"15.12.2026",…}`, all five supported currencies present.

**Done.**
- `Core` (additive, to be announced in the team chat): `ExchangeRates` (UAH per unit, UAH = 1, `convert(_:from:to:)`, `price(of:in:)`, `Decimal`) and `ExchangeRateService` with `ExchangeRateError` (`.network`, `.badStatus`, `.invalidResponse`, readable messages).
- `Data/Network/NBUExchangeRateService`: `dataTaskPublisher`, status check and decoding off main, delivery on main. Rates become `Decimal` from their shortest text, so `45.3354` stays exact. Cache in memory and `UserDefaults` (rates stored as text): no request while younger than an hour, last good rates returned when a request fails.
- `Data/InMemory/FixedExchangeRateService` (NBU rates of 15.12.2026) for unit tests and `-uiTesting`; `AppContainer` picks NBU on device. Settings gets the service through `AppCoordinator` → `SettingsCoordinator`.
- Settings: "Exchange rates in <base>" section with the other supported currencies, recomputed when the base currency changes, source and date in the footer, pull to refresh; a failed refresh keeps the shown rows.
- Tests: `ExchangeRatesTests` (2), `NBUExchangeRateServiceTests` (9, mocked `URLProtocol`, injected clock, no network), `SettingsRatesTests` (5), one UI test. Existing tests now pass the fixed service explicitly (no `Data` default inside a feature).

**Checks.**
- Live, in a throwaway UI test outside the repo (no `-uiTesting`): Settings showed 45,3354 / 48,785 / 58,4116 / 10,9248 UAH from NBU for 15 Dec 2026. It also showed the numbers follow the device region (comma), so the UI test now accepts "." or ",".
- README command (on top of the flaky-test fix):
```
** TEST SUCCEEDED **   81 tests, 0 failures, 0 Swift warnings
0  BudgetTracker.app 39             94.50% (1408/1490)
NBUExchangeRateService.swift 98.84%, ExchangeRates.swift 100%, SettingsViewModel.swift 99.17%
```

**Not done.** Not pushed. Iryna announces the new `Core` contract in the team chat; Kiril can use `ExchangeRateService` (and `SettingsRepository`) in Analytics by adding them to `AnalyticsCoordinator.init`, with the one-line `AppCoordinator` change through Iryna. Merge order: `fix/flaky-dealloc-test` first, then this branch.

## 2026-12-15: Analytics converts other currencies (Kiril, Claude Code / Claude Opus 5.5)

**Task.** Count transactions in other currencies in Analytics instead of skipping them, using Iryna's exchange rates (PR #8). Branch `analytics/currency-conversion` from `analytics/dashboard` (PR #10) with `origin/infra/currency-rates` merged in, because neither PR is in `main` yet. The only merge conflict was this log; both entries are kept.

**Done.**
- `AnalyticsService` converts each amount with `ExchangeRates.convert` and rounds it to cents (`Decimal`). The report counts converted and skipped records and keeps the rates day.
- `AnalyticsDashboardViewModel` takes an optional `ExchangeRateService`. Rates arrive as one more input of the same background pipeline; until they arrive, or if the request fails, totals stay base-currency-only.
- The dashboard shows "N records in other currencies are converted at NBU rates for <day>" and, for currencies without a rate, "... not counted: no exchange rate".
- `AnalyticsCoordinator` and `AppCoordinator` pass `container.exchangeRateService`.
- Tests: conversion and rounding in `AnalyticsServiceTests` (3 new), the texts in `AnalyticsContentBuilderTests` (1 new), rates arriving and failing in `AnalyticsDashboardViewModelTests` (2 new).

**Run** (CLAUDE.md command, iPhone 17 simulator), after merging the updated #10 (with #11 Categories and #12):
```
Executed 250 tests, with 0 failures (0 unexpected)
Executed 20 tests, with 2 failures (0 unexpected)
** TEST FAILED **
```
Both UI failures are in `TransactionsUITests` (Kseniia's), which this change does not touch: `testSwipeToDeleteRemovesTheRow` passed 2 of 2 reruns, `testSaveIsDisabledForEmptyOrZeroAmount` passed 1 of 2. Earlier runs failed on other tests in the same file, so these UI tests are timing-sensitive locally. All Analytics unit and UI tests passed. Merge conflicts in `AppContainer.swift`, `README.md` and this log kept both sides (`exchangeRateService` and `budgetNotifier`).

**Not done.** The PR depends on #8 and #10 and is opened as a draft; it is ready once both are merged.
