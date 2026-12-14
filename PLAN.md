# Plan: Data and infrastructure (Iryna)

Presentation: 15 Dec 2026. Priority: unblock the three feature owners first, then persistence, CI and Settings.

## Phase 0: skeleton (done)
- Xcode project with synchronized folders, app, unit test and UI test targets, a shared scheme with code coverage on.
- Layers: `App`, `Features/{Transactions,Categories,Analytics,Settings}`, `Data`, `Core`, `DesignSystem`.
- `Core`: `Transaction`, `Category`, `TransactionType`, `RepositoryError`, plus `TransactionRepository` and `CategoryRepository` with CRUD and `changes` publishers.
- `Data`: in-memory repositories (thread-safe, deliver on main) with seed data.
- `AppContainer` (DI), `ScreenFactory`, `AppCoordinator` with a 4-tab bar and one example route (Transactions → Add).

Acceptance: the CLAUDE.md test command passes. The four tabs show live counts from the repositories.

## Phase 1: Core Data
- Programmatic `NSManagedObjectModel` (no .xcdatamodeld, so there is no merge-unfriendly model file), `NSPersistentContainer`, and a background context for writes.
- `CoreDataTransactionRepository` and `CoreDataCategoryRepository` with the same protocols and the same `RepositoryError`s.
- `changes` delivered on the main thread after a background save.
- `AppContainer.makeDefault()` switches to Core Data. A launch argument keeps UI tests on a clean in-memory store. No feature code changes.
- Tests on an in-memory store (`/dev/null` URL): CRUD, errors, a background save reaches the main-thread publisher, a relaunch keeps data.

## Phase 2: CI
- `.github/workflows/test.yml`: `macos-15`, Xcode 26.x, the same `xcodebuild … -enableCodeCoverage YES test` command, then `xcrun xccov view --report --only-targets` printed in the log.

## Phase 3: if time remains
- Settings: base currency picker and "Clear all data" with a confirmation alert (`deleteAll()` on both repositories).
- Currency rates: URLSession + Combine client with a cache, tested with a mocked `URLProtocol`. Skip this if time is short.

## Risks
- A Core contract change after Phase 0 breaks teammates' builds, so announce it first and keep changes additive.
- Hand-written `project.pbxproj`: if Xcode rewrites it on open, commit that rewrite alone so it doesn't mix with feature work.
- Simulator flakiness ("Application failed preflight checks" / Busy): boot first with `xcrun simctl bootstatus "iPhone 17" -b`, and do the same step in CI. A local pass doesn't prove CI passes.
