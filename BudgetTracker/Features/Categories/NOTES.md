# Categories

Owner: Kristina
Scope: category CRUD, monthly budgets, notifications at 80% and 100%, design system.

Notes for this feature only (decisions, open questions, agent hints). Only the owner edits this file.

## Screens and routes (`CategoriesCoordinator`)
- **List** (`CategoriesViewController`): every category with this month's budget bar and status. "+" opens the form; tapping a row pushes the budget screen; swiping or long-pressing a row offers Edit and Delete (Delete asks first).
- **Budget** (`CategoryBudgetViewController`): progress bar, spent / limit / left, percentage, the monthly limit field (Save / Remove), Edit, and Delete. When the category disappears (deleted here, or "Clear all data"), `onClose` takes the screen off the stack.
- **Form** (`CategoryFormViewController`, presented as a sheet): name with a live icon preview, an icon grid and a colour grid. Duplicate names (ignoring case and spaces) can't be saved. Once something has changed, the sheet can't be swiped away by accident: it asks "Discard Changes?" first.

## Budget logic (`BudgetCalculator`, `BudgetStatus`)
- Only **expenses** in **the calendar month** that contains "now", in **the base currency**, count. There are no exchange rates (Iryna skipped them), so other currencies are ignored rather than added up wrong.
- `remaining = limit − spent` (negative when overspent), `overspent = max(0, spent − limit)`.
- Levels: under 80% → `underLimit`; 80% or more → `nearLimit`; `spent ≥ limit` with `spent > 0` → `limitReached`.
- Zero limit: allowed ("don't spend here"). With no spending it's fine (0%); any spending is over, with `usedPercent == nil` (no division by zero) and a full bar.
- Percentages are rounded **down**, so 99.9% never shows "100%".

## Notifications (`BudgetAlertMonitor`, `BudgetNotifications.swift`)
- The monitor lives for the whole session (the coordinator keeps it), because spending is added on the Transactions tab.
- It notifies on a **crossing**: the levels at launch are the baseline, so an already-over budget doesn't notify on every launch. From under 80% straight past 100%, only the 100% alert is sent. A new month starts over.
- `BudgetNotificationScheduling` is the protocol the feature uses. `UserNotificationBudgetScheduler` implements it with the async `UNUserNotificationCenter` API behind `UserNotificationCenterClient` (mocked in tests). It is also the center's delegate, so banners show while the app is open.
- Permission is asked when a limit is saved (in context, per HIG), or before the first alert if it never was.
- Under tests and `-uiTesting`, `AppContainer` passes `NoBudgetNotifications`, so no permission prompt blocks UI tests.

## Design system (`DesignSystem/`)
- `Palette`: semantic, Dark-Mode-aware colours (`positive`, `warning`, `negative`, `surface`, …) and the 13 category colours. A stored hex matching a palette colour's light **or** dark value is drawn as the adaptive system colour (the seed data stores some dark values).
- `Typography`: Dynamic Type fonts with weights, monospaced digits for money, `UILabel(style:weight:color:)`.
- `Spacing` (+ `xSmall`, `xLarge`), `CornerRadius`.
- Views: `CategoryIconView` (also used by Transactions' `TransactionCell`: `init()` + `configure(iconName:colorHex:)`, which accepts a missing category), `BudgetProgressView` (status is always also in text, never colour only), `CardView`.
- At accessibility text sizes, rows and headers stack vertically; icons and bars grow, up to twice their size.

## Gotcha
`@Published` sends **before** the property changes. In a sink, use the value passed in, not `viewModel.someProperty` (it is still the old one). The list's cells and the form's grids read what the sink received; `CategoriesCoordinatorTests.testListCellsShowTheNewestDataRightAway` fails without this.

## Changes outside this folder (for Iryna)
- `App/AppContainer.swift`: a new `budgetNotifier` (the real scheduler on device, `NoBudgetNotifications` under tests).
- `App/AppCoordinator.swift`: `CategoriesCoordinator` now also gets the transaction and settings repositories and the notifier.
- `Features/Transactions/Shared/CategoryIconView.swift` removed (it duplicated the design-system class name). Kseniia's code is otherwise unchanged.
- `Core` is unchanged.
