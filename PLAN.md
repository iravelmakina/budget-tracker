# Plan: Data and infrastructure (Iryna)

Presentation: 15 Dec 2026. Priority: unblock the three feature owners first, then persistence, CI and Settings.

## Phase 0: skeleton (done)
- Xcode project with synchronized folders, app, unit test and UI test targets, a shared scheme with code coverage on.
- Layers: `App`, `Features/{Transactions,Categories,Analytics,Settings}`, `Data`, `Core`, `DesignSystem`.
- `Core`: `Transaction`, `Category`, `TransactionType`, `RepositoryError`, plus `TransactionRepository` and `CategoryRepository` with CRUD and `changes` publishers.
- `Data`: in-memory repositories (thread-safe, deliver on main) with seed data.
- `AppContainer` (DI), `ScreenFactory`, `AppCoordinator` with a 4-tab bar and one example route (Transactions → Add).

Acceptance: the CLAUDE.md test command passes. The four tabs show live counts from the repositories.

## Phase 1: Core Data (done, merged in PR #3)
- Programmatic `NSManagedObjectModel` (no .xcdatamodeld, so there is no merge-unfriendly model file), `NSPersistentContainer`, and background contexts for reads and writes.
- A generic `CoreDataStore` mirrors `InMemoryStore`. `CoreDataTransactionRepository` and `CoreDataCategoryRepository` implement the same protocols with the same `RepositoryError`s.
- `changes` is delivered on the main thread after a background save.
- `AppContainer.makeDefault()` uses Core Data: SQLite on device, seeded once; in-memory under `-uiTesting` and unit tests. No feature or Core code changed.
- Tests on an in-memory store: CRUD, errors, exact `Decimal` round trip, sorting, a background save reaching the main-thread subscriber, 50 concurrent writes, data surviving a reopened SQLite file, repository deallocation, and the container's storage choice.

Acceptance: 40 unit + 2 UI tests pass, coverage 94.92%. Checked by hand on the simulator: the first launch seeds 10 transactions and 5 categories, and a relaunch keeps them without duplicates.

## Review fixes and per-feature coordinators (done)
- PR #5: fixes from five independent reviews (Core Data write race, settings delivery, accessibility, tests that could not fail, docs). Details in `AGENT_WORKLOG.md`.
- Per-feature coordinators: `TransactionsCoordinator`, `CategoriesCoordinator`, `AnalyticsCoordinator`, `SettingsCoordinator` each own their tab's screens and routes; `AppCoordinator` only builds the tabs and starts them; `ScreenFactory` is removed. Reason: every feature owner adding screens tonight would otherwise edit the same two files. It's the structure from the 23 Nov lecture.

## Phase 2: CI (done, PR #1)
- `.github/workflows/test.yml`: `macos-15-intel` (the arm64 queue kept timing out), Xcode 26.x, the same `xcodebuild … -enableCodeCoverage YES test` command, then `xcrun xccov view --report --only-targets` printed in the log.

## Phase 3: Settings (done, merged in PR #4)
- New Core protocol `SettingsRepository` (additive; nothing existing changed). Implementations: `UserDefaultsSettingsRepository` (app) and `InMemorySettingsRepository` (tests, `-uiTesting`).
- Settings screen: an inset-grouped table with base currency (opens a picker of UAH/USD/EUR/GBP/PLN through the coordinator), a count of stored data, and a red "Clear all data" row with a confirmation alert. Transactions are deleted before categories; errors are shown in an alert.
- Tests: view models (counts, currency, clear, failure path, navigation closure, deallocation), the picker, UserDefaults persistence and main-thread delivery, and 3 UI tests (change currency, cancel clear, clear empties every screen).

Acceptance: 51 unit + 5 UI tests pass, coverage 94.45%.

## Phase 4: Exchange rates (branch `infra/currency-rates`)
- Was skipped for time in Phase 3; added before the presentation because it is part of the infrastructure task.
- New Core contract, additive: `ExchangeRates` (UAH per unit, `convert`, `price`) and `ExchangeRateService` with `ExchangeRateError`. Announce in the team chat; Analytics can use it for totals in the base currency.
- `NBUExchangeRateService`: NBU public API (has UAH, no key), `URLSession` + Combine, decode off main, deliver on main, `Decimal` from text. Cache in memory and `UserDefaults`: fresh for an hour, last good rates on failure.
- `FixedExchangeRateService` for unit tests and `-uiTesting`, so no test touches the network.
- Settings: an "Exchange rates in <base>" section, pull to refresh, error row when there are no rates.
- Tests: conversion maths; the client with a mocked `URLProtocol` and an injected clock (exact decoding, main-thread delivery, fresh cache = no request, expiry, cache survives a relaunch, failed refresh falls back, 503, bad JSON, no connection, deallocation); the Settings view model (rows, base-currency change, error, failed refresh keeps rows, deallocation); one UI test.

## Risks
- A Core contract change after Phase 0 breaks teammates' builds, so announce it first and keep changes additive.
- Hand-written `project.pbxproj`: if Xcode rewrites it on open, commit that rewrite alone so it doesn't mix with feature work.
- Simulator flakiness ("Application failed preflight checks" / Busy): boot first with `xcrun simctl bootstatus "iPhone 17" -b`, and do the same step in CI. A local pass doesn't prove CI passes.
