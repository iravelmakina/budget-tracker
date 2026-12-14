# Settings

Owner: Iryna
Scope: base currency, exchange rates (NBU), clear all data.

Notes for this feature only (decisions, open questions, agent hints). Only the owner edits this file.

- The confirmation alert for "Clear all data" lives in `SettingsViewController`: it's a question about this screen, not navigation. The view model only runs `clearAllData()` after the user confirms.
- Navigation to the currency picker goes through `SettingsCoordinator` (`onSelectBaseCurrency` → `showCurrencyPicker()`, then `onFinish` pops back).
- `clearAllData()` deletes transactions first, so a failure never leaves transactions pointing at deleted categories.
- Demo data is not re-added after clearing (`AppContainer.seededDefaultsKey`).
- Exchange rates come from `ExchangeRateService` (Core); the coordinator passes it in, so this folder never sees URLSession. The rows are prices of the other supported currencies in the base currency, recomputed when the base currency changes. A failed refresh keeps the rows already shown; the error row appears only when there are no rates at all.
