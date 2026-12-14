# Transactions

Owner: Kseniia
Scope: transaction list, add/edit form, amount parsing, grouping by day.

Notes for this feature only (decisions, open questions, agent hints). Only the owner edits this file.
The placeholder view controller and view model here are meant to be replaced.

## Decisions
- `TransactionsCoordinator` gets `categoryRepository` (row icons, colours, names; the category picker) and `settingsRepository` (base currency as the default for a new transaction). Wired in `AppCoordinator.start()`; announced to Iryna.
- Transactions tests live in `BudgetTrackerTests/Transactions/` and `BudgetTrackerUITests/Transactions/`, not in the shared `Feature*Tests` files.
- `Category` has no income/expense type, so the category picker shows every category (sorted by name, as the repository returns them). Core is not changed. Switching the transaction type keeps the selected category.
- Amounts are stored positive (`Transaction.amount`); the sign comes from `type` and is only added when displaying.
- An edited transaction keeps its own currency; only new ones take the base currency.
- A transaction whose category was deleted is shown as "Uncategorised".
