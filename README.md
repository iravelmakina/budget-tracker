# Budget Tracker

A personal finance app for iOS: log income and expenses, set monthly budgets per category, and see where the money goes.
It's the final project for SE250 Apple Platform Development (KSE), built by a team of four.

- UIKit screens built in code (no storyboards, no SwiftUI), iOS 17+
- MVVM + Coordinator, dependency injection through one container (no singletons or service locators; the only `static let` is the immutable Core Data schema, `CoreDataModel.shared`)
- Combine for data flow from repositories to view models to views

## Build and test

Requirements: Xcode 26 (CI uses 26.3, local runs used 26.6) and an "iPhone 17" simulator.

```bash
xcodebuild -project BudgetTracker.xcodeproj -scheme BudgetTracker -destination 'platform=iOS Simulator,name=iPhone 17' -enableCodeCoverage YES test
```

To get a coverage summary, add `-resultBundlePath build/tests.xcresult` to that command, then run:

```bash
xcrun xccov view --report --only-targets build/tests.xcresult
```

Or open `BudgetTracker.xcodeproj` in Xcode and press ⌘U.

If tests fail with `Application failed preflight checks` / `Busy`, the simulator was still booting when the test launched the app. Boot it and wait until it's ready, then run the tests again:

```bash
xcrun simctl bootstatus "iPhone 17" -b
```

## CI

`.github/workflows/test.yml` runs on every pull request and every push to `main` (GitHub-hosted `macos-15`, Xcode 26.3, iPhone 17 simulator).
It boots the simulator, runs the same `xcodebuild … test` command as above, and prints the coverage report in the log and the run summary.
The job fails if app line coverage drops below **50%**. When a run fails, its `.xcresult` is attached to the run as an artifact.

## Project setup: why synchronized folders

The project uses Xcode's **synchronized folders**: each target points at a folder (`BudgetTracker/`, `BudgetTrackerTests/`, `BudgetTrackerUITests/`), and every file inside it is part of that target automatically.
Adding, moving or deleting a Swift file **does not change `project.pbxproj`**. Four people adding files in parallel would otherwise conflict in that file constantly.
No extra tool (such as XcodeGen) has to be installed on every machine and in CI.

Only change `project.pbxproj` for build settings, new targets or Swift packages, and tell the team when you do.
A non-Swift file inside `BudgetTracker/` is copied into the app as a resource. The feature `NOTES.md` files are excluded from that.

## Structure

Dependencies only point downwards: `Features` see only `Core` (protocols, models) and `DesignSystem`; `Data` implements `Core`; only `App` knows `Data` and wires everything together.

```
BudgetTracker/
  App/            composition root: AppDelegate, SceneDelegate, AppContainer (DI), AppCoordinator (tab bar + one coordinator per feature)
  Features/       one folder per feature, each with its own coordinator, view models, view controllers and NOTES.md
    Transactions/
    Categories/
    Analytics/
    Settings/
  Data/           CoreData/ (the app's storage), Settings/ (UserDefaults), Network/ (NBU exchange-rate API), InMemory/ (test fakes, UI-test launches and the fallback if the store can't open), seed data
  Core/           models (Transaction, Category, ExchangeRates) and repository/service protocols. The shared contract.
  DesignSystem/   Palette (Dark Mode colours), Typography (Dynamic Type), Spacing, reusable views (CategoryIconView, BudgetProgressView, CardView)
BudgetTrackerTests/     unit tests (XCTest)
BudgetTrackerUITests/   UI tests (XCUITest)
```

Rules:
- `Features` use only the protocols in `Core` (`TransactionRepository`, `CategoryRepository`, `SettingsRepository`, `ExchangeRateService`), never a concrete store or URLSession.
- View controllers don't navigate. They call their view model, the view model calls a closure, and the feature's coordinator (e.g. `TransactionsCoordinator`) pushes the next screen. `AppCoordinator` only builds the tabs and starts the four feature coordinators, as in the 23 Nov lecture ("main coordinator… switching between those subcoordinators").
- View models don't import UIKit. They expose state as `@Published` properties.
- Escaping closures and Combine `sink`s capture `[weak self]`.
- Money is `Decimal`, never `Double`.

## Data contract (`Core`)

- `Transaction`: `id`, `amount: Decimal` (always positive), `currencyCode`, `type` (`.income` / `.expense`), `categoryID`, `date`, `note`
- `Category`: `id`, `name`, `iconName` (SF Symbol), `colorHex` ("#RRGGBB", use `UIColor(hex:)`), `monthlyLimit: Decimal?`
- Repositories: `fetchAll`, `fetch(id:)`, `add`, `update`, `delete(id:)`, `deleteAll`. Errors are `RepositoryError.notFound`, `.duplicateID` and `.storageFailure(reason)`; each has a readable `localizedDescription`. Concurrent writes are serialized, so adding the same id twice at once stores it once.
- `changes: AnyPublisher<[Model], Never>` sends the full current list on subscribe and again after every write, **always on the main thread**.
- `SettingsRepository`: `baseCurrencyCode` ("UAH" by default), `baseCurrencyChanges` (same delivery rules), `setBaseCurrency(_:)`. Use it, for example, as the default currency of a new transaction or for Analytics totals. It's in `AppContainer.settingsRepository`; in tests, use `InMemorySettingsRepository`.

- `ExchangeRateService`: `latestRates()` → `AnyPublisher<ExchangeRates, ExchangeRateError>`, one value then finished (or a failure), **on the main thread**. `ExchangeRates` holds how many UAH one unit of each currency costs (UAH is 1) and does the maths: `convert(_:from:to:)` and `price(of:in:)` return `Decimal?` (`nil` for an unknown currency). Errors: `.network(reason)`, `.badStatus(code)`, `.invalidResponse`, each with a readable `localizedDescription`. Use it, for example, for Analytics totals in the base currency.

Changes to `Core` go through Iryna and are announced in the team chat, because everyone compiles against it.

## Exchange rates

- Source: the National Bank of Ukraine's public API (`bank.gov.ua/NBUStatService/v1/statdirectory/exchange?json`), no key. It gives every rate against UAH, the app's default currency.
- `Data/Network/NBUExchangeRateService.swift`: `URLSession.dataTaskPublisher` (Combine); the answer is checked and decoded off the main thread and delivered on main. Rates are turned into `Decimal` from their text, so `45.3354` stays exact.
- Cache: the last good rates are kept in memory and in `UserDefaults`. For an hour they are used without any request; after that a new request is made, and if it fails, the last good rates are shown instead of an error (works offline).
- Settings shows the rates in the base currency (pull down to refresh).
- Tests never use the network: the client is tested with a mocked `URLProtocol` and a fixed clock, and unit tests and `-uiTesting` launches get `FixedExchangeRateService` (NBU rates of 15.12.2026).

## Storage

- The app stores data with **Core Data** in `Application Support/BudgetTracker.sqlite`. Demo data is added on the very first launch only, so "Clear all data" really clears it.
- The schema is built in code (`Data/CoreData/CoreDataModel.swift`); there's no `.xcdatamodeld` file.
- Every read and write runs on a background context (`performAndWait`), and `changes` delivers on the main thread, the same as the in-memory version.
- Launching with `-uiTesting` (UI tests do this) or running unit tests uses a fresh **in-memory** Core Data store with demo data, so test runs never touch real data.
- Only `App/AppContainer.swift` chooses the storage. Features use the `Core` protocols, so they work unchanged with either implementation.

## Who owns what

| Area | Owner | Folder |
|---|---|---|
| Transactions: list, add/edit form | Kseniia | `Features/Transactions` |
| Categories and budgets, notifications, design system | Kristina | `Features/Categories`, `DesignSystem` |
| Analytics: dashboard, charts | Kiril | `Features/Analytics` |
| Data and infrastructure: Core, Data, App wiring, Settings, CI | Iryna | `Core`, `Data`, `App`, `Features/Settings`, `.github` |

## How to add a screen

1. Create the view model in your feature folder. Import only `Foundation`/`Combine`, take repositories as `init` parameters, and expose `@Published` state plus `var onSomething: (() -> Void)?` closures for navigation.
2. Create the view controller next to it. It takes the view model in `init`, builds views in code, and binds with `viewModel.$state.sink { [weak self] … }.store(in: &cancellables)`.
3. In **your feature's coordinator** (`Features/<Name>/<Name>Coordinator.swift`), add a `show…()` method that builds the view model and view controller and pushes it, and set the closure that triggers it with `[weak self]`. You only touch files in your own folder.
   The existing **Transactions → +** button is a working example: `TransactionsCoordinator.start()` sets `onAddTransaction`, and `showAddTransaction()` pushes the screen. Settings → Base currency → picker is a second one.
4. If your feature needs a repository it doesn't have yet, add it to your coordinator's `init` and pass it from `AppCoordinator.start()`. That one-line change in `App/` goes through Iryna.
5. Add unit tests for the view model with `InMemoryTransactionRepository` / `InMemoryCategoryRepository` / `InMemorySettingsRepository` as fakes, and a route test like `FeatureCoordinatorTests`. No mocking framework needed.
6. If you replace a placeholder, update the tests that check it in the same PR (`TabNavigationUITests`, `SettingsUITests`, `FeatureViewModelTests`, `AppCoordinatorTests`, `FeatureCoordinatorTests`).

## Process

- `PLAN.md`: phases and acceptance criteria.
- `AGENT_WORKLOG.md`: every AI-assisted task, with the command run and its real result.
- `CLAUDE.md`: short shared guide for AI agents. Feature-specific notes go in that feature's `NOTES.md`.
