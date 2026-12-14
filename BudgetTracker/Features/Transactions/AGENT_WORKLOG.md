# Transactions agent worklog

Owner: Kseniia. Every AI-assisted task on the Transactions feature: the task, what was reviewed, the decision, and the exact command with its real result. The shared `AGENT_WORKLOG.md` in the repository root holds the infrastructure entries.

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

## 2026-12-14: own worklog for Transactions (Kseniia, Claude Code / Claude Opus 5.5)

**Task.** Kseniia's decision: keep the Transactions agent log in the feature folder, like `NOTES.md`, so four people don't edit one file.

**Done.** The six Transactions entries moved here unchanged; the root `AGENT_WORKLOG.md` is back to its state on `main`; `NOTES.md` points to this file.

**Run.** `xcodebuild … build-for-testing` (CLAUDE.md destination): `** TEST BUILD SUCCEEDED **`.

## 2026-12-15: coordinator test timeout on slower CI runners (Kseniia, Claude Code / Claude Opus 5.5)

**Task.** CI on Kiril's analytics PR (run 49404291026, `macos-15-intel`) failed one test: `TransactionsCoordinatorTests.testAddPresentsAnEmptyFormModally`, "Asynchronous wait failed: Exceeded timeout of 3 seconds". The same test passed on arm64 runners (main at `2c7ea52`, Kiril's `a75c42d`). Diagnosis was pasted in by Kseniia; not a bug, the first modal animation is slower on Intel.

**Done.** Wait limits in `TransactionsCoordinatorTests` raised from 3 to 10 seconds (`waitUntil` default and the deallocation wait). The limit is only an upper bound; on a fast machine the tests finish as soon as the condition holds.

**Run.** `xcodebuild … -only-testing:BudgetTrackerTests/TransactionsCoordinatorTests test` (CLAUDE.md destination): `Executed 6 tests, with 0 failures (0 unexpected) in 12.075 seconds`, `** TEST SUCCEEDED **`. Not verified on an Intel runner locally; CI on the PR will show it.

## 2026-12-15: transactions without a category (Kseniia, Claude Code / Claude Opus 5.5)

**Task.** Let a transaction be saved without a category. Kseniia decided to make the Core and Data change herself in this PR instead of waiting for Iryna; Iryna reviews it.

**Shared code changed (needs Iryna's review).**
- `Core/Models/Transaction.swift`: `categoryID: UUID?`.
- `Data/CoreData/CoreDataModel.swift`: `categoryID` attribute optional. `CoreDataMapping.swift`: a record without `categoryID` is read with `nil` instead of being skipped.
- `BudgetTrackerTests/SeedDataTests.swift`: one line adapted to the optional id. New `CoreDataOptionalCategoryTests`.
- Other features (Analytics, Categories) don't read `categoryID` today; Analytics will need a bucket for `nil` if it groups by category.

**Existing stores.** Changing optionality changes the model's version hash, so I checked that a SQLite store written with the old model (category required) still opens with the new one and keeps its rows; it does (lightweight migration inferred by `NSPersistentContainer`). Kept as `testStoreSavedBeforeCategoryBecameOptionalStillOpensWithItsRows`. With the mapping changed back to skip records without a category, `testTransactionWithoutACategoryIsStoredAndReadBack` failed (`("[]") is not equal to …`); restored.

**Transactions.** Save needs only a valid amount. The category row shows "None"; the picker has a "No Category" row on top (and a footer hint when there are no categories). The list shows such rows as "Uncategorised". Tests: form view model (save enabled without a category, saving stores `nil`), picker view model (choosing none), form controller ("None"), coordinator (picker rows moved to section 1), UI test `testTransactionCanBeSavedWithoutACategory`.

**Run** (CLAUDE.md command with a result bundle; counts from `xcresulttool`):
```
** TEST SUCCEEDED **
Passed total 132 passed 132 failed 0
0  BudgetTracker.app 57             92.18% (2711/2941)
```
