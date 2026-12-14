# Transactions

Owner: Kseniia
Scope: transaction list, add/edit form, amount parsing, grouping by day.

Notes for this feature only (decisions, open questions, agent hints). Only the owner edits this file.

## Decisions
- `TransactionsCoordinator` gets `categoryRepository` (row icons, colours, names; the category picker) and `settingsRepository` (base currency as the default for a new transaction). Wired in `AppCoordinator.start()`; announced to Iryna.
- Transactions tests live in `BudgetTrackerTests/Transactions/` and `BudgetTrackerUITests/Transactions/`, not in the shared `Feature*Tests` files.
- `Category` has no income/expense type, so the category picker shows every category (sorted by name, as the repository returns them). Core is not changed. Switching the transaction type keeps the selected category.
- Amounts are stored positive (`Transaction.amount`); the sign comes from `type` and is only added when displaying.
- An edited transaction keeps its own currency; only new ones take the base currency.
- A transaction whose category was deleted is shown as "Uncategorised".
- Save, update and delete errors are shown as an alert; the list has no separate error state.
- No screen factory: `TransactionsCoordinator` is the module's single entry point and builds its screens itself, like the other features' coordinators.
- `@Published` sends the new value before the property changes (`willSet`). A sink must render the value it receives, never re-read the property: re-reading showed the old category in the form row.
- No comments in the module's code or tests; reasons live here and in `AGENT_WORKLOG.md`.
- A test is kept only if it protects a requirement, a bug we hit, or a spot that is easy to get wrong (dates, `Decimal`, memory cycles, UIKit wiring). Coverage is reported, not targeted.
