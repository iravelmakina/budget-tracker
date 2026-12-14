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

## 2026-12-14: Transactions setup and step 2, parsing and grouping (Kseniia, Claude Code / Claude Opus 5.5)

**Task.** Plan the Transactions module from Core (no Core changes), then build its pure logic with tests. Branch `feature/transactions`.

**Decisions reviewed by Kseniia, one by one.**
- `TransactionsCoordinator` also gets `categoryRepository` and `settingsRepository`; the call in `AppCoordinator.start()` changes (Iryna's file, README step 4, announced to her).
- Transactions tests move out of the shared `Feature*Tests` / `TabNavigationUITests` into `Transactions/` folders of both test targets.
- `Category` has no income/expense type, so the category picker will show every category; Core stays as it is.
- Recorded in `Features/Transactions/NOTES.md`.

**Built (step 2).** `Features/Transactions/Shared/`: `AmountParser` (text → positive `Decimal` or a typed error; "," or "." separator, spaces ignored, max 2 fraction digits and 999 999 999.99; plus a keystroke check with the same rules), `TransactionGrouper` (sections per calendar day in the given calendar and time zone, "Today" / "Yesterday" / date with the year only for past years, net totals per currency, filter), `MoneyFormatter` (sign written out with U+2212 minus), `TransactionFilter`, `DateProvider`, section/row types. Tests: `AmountParserTests` (table-driven), `TransactionGrouperTests`, `MoneyFormatterTests`, with `FixedDateProvider` and fixed calendars and locales.

**Checked by hand.** `uk_UA` currency output on macOS: `1 000,00 ₴` with U+00A0 between thousands and before the sign; the simulator gives the same (the formatter tests pass).

**Run** (CLAUDE.md command with a result bundle and derived data in the scratchpad):
```
Test Suite 'BudgetTrackerTests.xctest' passed
Test Suite 'BudgetTrackerUITests.xctest' passed
** TEST SUCCEEDED **
0  BudgetTracker.app 41             95.16% (1358/1427)
```
Unit tests: 80 (59 before + 21 new). Coverage of the new files: `AmountParser` 98.53%, `TransactionGrouper` 97.26%, `MoneyFormatter` 96.30%, `TransactionFilter` 100%; `SystemDateProvider` 0% (only the app uses it).

**Proving the tests can fail.** Temporarily allowed 3 fraction digits and sorted days oldest first: `AmountParserTests` 5 failures, `TransactionGrouperTests` 3 failures (e.g. `["Yesterday", "Today"]` is not equal to `["Today", "Yesterday"]`). Files restored.

**Noticed, not ours.** One full run failed once in `CoreDataRepositoryTests.testStoreIsReleasedWhileItsMainThreadUpdateIsStillQueued` ("the queued main-thread update keeps the store alive"); the next three unit runs passed. Timing-dependent; reported to Iryna. Xcode, while open, rewrites `project.pbxproj` (same settings, sections reordered); those rewrites are discarded, not committed.

## 2026-12-14: Transactions step 3, view models (Kseniia, Claude Code / Claude Opus 5.5)

**Task.** The three view models of the module and their unit tests, no UIKit.

**Built.**
- `TransactionsListViewModel`: `State` is `loading` / `empty(noTransactions | noExpenses | noIncome)` / `content([TransactionSection])`. Transactions, categories and the filter are combined with `CombineLatest3`; grouping runs on a serial background queue and only the result is set on main. Delete runs off main through `BackgroundRunner`; success sends `deleteSucceeded` (for the haptic), failure sets `errorMessage` (an alert over the list).
- `TransactionFormViewModel`: add / edit modes, field inputs as methods, `isSaveEnabled` and `hasUnsavedChanges` derived with `CombineLatest` and `assign(to: &$…)` (no strong reference to `self`). Amounts are compared by value, so "1250.50" equals the prefilled "1250,5". New transactions take the base currency from `SettingsRepository`; edited ones keep theirs. Note limited to 100 characters, future dates clamped, save / delete off main, errors keep the form.
- `CategoryPickerViewModel`: every category (no type in `Category`), current selection, `onSelect`.
- `Shared/BackgroundRunner` (serial queue, result on main), `AmountParser.editingText(for:locale:)`, `MoneyFormatter.currencySymbol(for:)`.
- Tests: `TransactionsListViewModelTests`, `TransactionFormViewModelTests`, `CategoryPickerViewModelTests`, with `MockTransactionRepository` (records writes, can throw) and `waitForValue` (expectations, no `sleep`).

**Deviation from the brief.** `State` has no `error` case: the only errors come from writes, and replacing the list with an error screen would hide the data, so they are an alert (`errorMessage`).

**Kseniia's request.** No comments in the module's code and tests; 103 comment lines removed from the files written so far.

**Run** (CLAUDE.md command with a result bundle):
```
Executed 115 tests, with 0 failures (0 unexpected)
Executed 7 tests, with 0 failures (0 unexpected)
** TEST SUCCEEDED **
0  BudgetTracker.app 45             96.00% (1705/1776)
```
View model coverage: list 100%, form 100%, picker 100%, `BackgroundRunner` 100%.
Repeat run of the three view-model test classes with `-test-iterations 5`: `Executed 165 tests, with 0 failures`.

**Proving the memory tests can fail.** With `[weak self]` removed from the list's state sink and the form's save completion, `testDeallocatesWithDeleteStillRunning` and `testDeallocatesWithSaveStillRunning` failed (`XCTAssertNil failed: "BudgetTracker.TransactionsListViewModel"` / `"…TransactionFormViewModel"`). Files restored.

## 2026-12-14: Transactions step 4, screens (Kseniia, Claude Code / Claude Opus 5.5)

**Task.** UIKit screens for the list, the add / edit form and the category picker; replace the placeholder.

**Built.**
- List: `TransactionsListViewController` (inset-grouped table, `UITableViewDiffableDataSource<Date, UUID>`, changed rows reconfigured, headers refreshed with the day's net total), `TransactionCell` (category icon in its colour, name, one-line note, signed amount, green for income; vertical layout at accessibility text sizes; one VoiceOver label per row), `TransactionsSectionHeaderView`, `TransactionsEmptyStateView` ("No transactions yet" with "Add transaction"; "No expenses yet" / "No income yet" for the filter), `TransactionRowFormatter` (row text and VoiceOver label, e.g. "Groceries, expense, 250.00 Ukrainian hryvnias, 14 December, note: Silpo"). Filter segmented control, "+" button, swipe "Delete" with success haptic, error alert.
- Form: `TransactionFormViewController` with type, amount (decimal pad, currency symbol, "Done" toolbar, focused when adding), category row or a hint when there are no categories, compact date picker capped at now, note (100 characters), inline amount error, "Delete Transaction" with confirmation, "Discard changes?" on Cancel and on swipe-down (`isModalInPresentation`, `presentationControllerDidAttemptToDismiss`).
- `CategoryPickerViewController`; `CategoryIconView`, `Haptics`.
- `TransactionsCoordinator`: list as the root, form presented in its own navigation controller, picker pushed inside it; closures capture `self`, the form view model and the form navigation controller weakly.
- Placeholder `TransactionsViewController` / `TransactionsViewModel` and their test removed. Teammates' tests updated by one line each, as README step 6 asks: `AppCoordinatorTests` (list type), `SettingsUITests` (empty Transactions screen after "Clear all data"), `TabNavigationUITests` (`transactions.list`).

**Found by looking at screenshots, not by tests.** After picking a category the row still said "Choose" while Save was enabled. Cause: `@Published` sends the new value before the property changes (`willSet`), and the sink reloaded the row, which re-read the old value from the view model. Fix: the form and the picker render the values the publisher sent. Regression test `TransactionFormViewControllerTests.testSelectedCategoryAppearsInItsRow`; with the old line put back it fails (`"Choose"` is not equal to `"Groceries"`).

**Also checked.** `NumberFormatter` with `.currencyPlural` ignores `currencyCode` (it said "British pounds" for UAH in `en_GB`); the currency is passed through `Locale.Components` instead. The first UI run failed on `staticTexts["Today"]` because the header's label includes the total; the test now matches the label prefix.

**Run** (CLAUDE.md command with a result bundle):
```
Executed 123 tests, with 0 failures (0 unexpected)
Executed 7 tests, with 0 failures (0 unexpected)
** TEST SUCCEEDED **
0  BudgetTracker.app 57             84.54% (2489/2944)
```
App coverage fell from 96% because the new screens are only partly driven by UI tests so far (picker controller 0%, form controller 59%); step 6 adds the UI flows.

## 2026-12-14: Transactions step 5, coordinator (Kseniia, Claude Code / Claude Opus 5.5)

**Task.** Coordinator in `Coordinator/`, route tests, proof that it holds no screens in a cycle.

**Decision reviewed by Kseniia.** No `TransactionsScreenFactory`: the coordinator is already the module's single entry point, like the other features' coordinators, and the routes were wired in step 4 to make the screens reachable.

**Done.**
- `TransactionsCoordinator` moved to `Features/Transactions/Coordinator/` (synchronized folders: no `project.pbxproj` change).
- `TransactionFormViewController.viewModel` is internal instead of private, so route tests can save / cancel the presented form.
- `TransactionsCoordinatorTests` (window attached to the host app's scene): list is the root; add presents an empty form modally with the form as presentation delegate; edit presents the prefilled form; picking a category in the pushed picker sets it on the form and pops back; save dismisses with one success haptic (spy); cancel dismisses with none; coordinator, list, form and form view model are freed after dismissal.

**Proving the memory test can fail.** With `formNavigation` captured strongly in `onFinish`: `XCTAssertNil failed: "<BudgetTracker.TransactionFormViewController …>" - form screen` and `… "BudgetTracker.TransactionFormViewModel" - form view model`. With `self` captured strongly in `onEditTransaction` the coordinator is not freed either. Files restored.

**Run** (CLAUDE.md command with a result bundle):
```
Executed 128 tests, with 0 failures (0 unexpected)
Executed 7 tests, with 0 failures (0 unexpected)
** TEST SUCCEEDED **
0  BudgetTracker.app 57             88.25% (2598/2944)
```
Coordinator 96.34%, picker controller 93.06%, form controller 62.27% (UI flows in step 6). The route tests take about 12 s because `XCTNSPredicateExpectation` polls about once a second; no `sleep` is used.

## 2026-12-14: Transactions step 6, UI tests and test review (Kseniia, Claude Code / Claude Opus 5.5)

**Task.** UI tests for the key flows; then, at Kseniia's request, review every test by need rather than coverage.

**UI tests** (`TransactionsUITests`, `-uiTesting`): add (row appears between the "Today" and "Yesterday" headers), Save disabled for empty / zero / cleared amount, amount field rejects a third decimal digit and a second separator, edit updates the row, swipe delete, delete from the edit form, Cancel with changes asks to discard. Rows are found by their VoiceOver label. With `AmountParser` temporarily accepting 0, the validation test failed (`XCTAssertFalse failed - zero amount`); restored.

**Test review, decided by Kseniia.** Rule: a test stays only if it protects a requirement, a bug we hit, or an easy-to-get-wrong spot; coverage is reported, not targeted (recorded in NOTES.md). Removed 15 tests that duplicated another layer or checked a pass-through, including the coordinator's "list is the root" test mentioned in step 5 (`AppCoordinatorTests` covers it) and the UI filter and seed-list tests.

**Audit by a read-only sub-agent (Claude Fable 5.2), findings checked before acting.**
- Real bug: editing a transaction whose category was deleted opened with unsaved changes (Cancel asked to discard, swipe-down blocked), because the initial draft used the stored category id while the category field was already `nil`. New test `testEditWithADeletedCategoryHasNoUnsavedChanges` failed on the old code (`XCTAssertFalse failed`), passes with the fix (`categoryID: category?.id`).
- Removed: `CategoryPickerViewModel.isSelected(at:)` (unused after the step-4 fix), the unreachable `maximumAmount` guard and constant, `MockTransactionRepository.updateError`, init parameters nobody passes (`parser`, `runner`, `groupingQueue`, `rowFormatter`, `queue`, `diameter`, coordinator `dateProvider`), duplicate guards in the form controller, the double initial filter selection, ten accessibility identifiers no test uses.
- Kept on purpose: date and note limits both in the view model and in UIKit; `TransactionFormResult.saved` / `.deleted`.

**Run** (CLAUDE.md command with a result bundle; counts from `xcresulttool`):
```
Passed total 128 passed 128 failed 0   (BudgetTrackerTests 116, BudgetTrackerUITests 12)
** TEST SUCCEEDED **
0  BudgetTracker.app 57             92.14% (2698/2928)
Transactions module: 25 files 90.94% (1606/1766)
```

## 2026-12-14: Transactions step 7, final check (Kseniia, Claude Code / Claude Opus 5.5)

**Task.** Final run, module coverage, stability, presentation points.

**Full run.** The step-6 run is on the same code (commit `9c84989`): 128 tests (116 unit, 12 UI), 0 failures; app 92.14%, Transactions module 90.94% (1606/1766). Per file: view models, coordinator, `BackgroundRunner`, filter 100%; `AmountParser` 97.3%, grouper 97.3%, row formatter 97.8%, `MoneyFormatter` 94.3%; controllers 84.6–92.9%; cells and small views 80–90%. The lines left uncovered are mostly `init(coder:)` and trait-change layout for accessibility text sizes.

**Stability.** `-only-testing:BudgetTrackerTests -test-iterations 5`: 580 runs, 1 failure, in the infrastructure test `CoreDataRepositoryTests.testStoreIsReleasedWhileItsMainThreadUpdateIsStillQueued` ("the queued main-thread update keeps the store alive"), the same flaky test as in the test-move step; reported to Iryna. No Transactions test failed.

**Not verified.** CI (Xcode 26.3) has not run this branch; local runs use Xcode 27.2 and are not proof that CI passes.
