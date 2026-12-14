# Artifacts

Evidence behind the claims in `AGENT_WORKLOG.md`. These are real outputs, not hand-written. Test logs are filtered to the test lines (each file's header says so) and local paths are removed; nothing else is changed.

| File | What it is |
|---|---|
| `xcodebuild-test.txt` | Local run of the README test command on 2026-12-14 (Xcode 26.6, iPhone 17): every test case and the totals. 26 unit + 2 UI tests passed. |
| `coverage.txt` | Code coverage from that same run: 95.29% (546/573 lines) for `BudgetTracker.app`, with a per-file breakdown. |
| `phase1-xcodebuild-test.txt` | Run after adding Core Data (branch `infra/core-data`): 40 unit + 2 UI tests passed. |
| `phase1-coverage.txt` | Coverage from that run: 94.92% (878/925 lines), per file, including the new `Data/CoreData` files. |
| `phase3-xcodebuild-test.txt` | Run after adding Settings (branch `infra/settings`): 51 unit + 5 UI tests passed. |
| `phase3-coverage.txt` | Coverage from that run: 94.45% (1090/1154 lines), per file. |
| `phase3-settings-screen.png` | Simulator screenshot (iPhone 17) of the new Settings screen with the on-device data. |
| `review-fixes-xcodebuild-test.txt` | Run after the review fixes (branch `infra/review-fixes`): 55 unit + 6 UI tests passed. |
| `review-fixes-coverage.txt` | Coverage from that run: 94.75% (1156/1220 lines), per file. |
| `categories-xcodebuild-test.txt` | Run after the Categories feature merged with `main` (branch `feature/categories`, Kristina): 189 unit + 17 UI tests passed. |
| `categories-coverage.txt` | Coverage from that run: 91.15% (4285/4701) lines, per file. |
| `categories-list-light.png`, `categories-budget-dark.png`, `categories-form-light.png` | Simulator screenshots (iPhone 17) of the category list, the budget screen in Dark Mode, and the add form. |
| `categories-list-accessibility-xl.png` | The list at the Accessibility Extra Large text size: icon above the text, nothing cut off. |

CI runs of the same command on GitHub Actions (`macos-15`, Xcode 26.3):
- PR #1 (`infra/ci`): https://github.com/iravelmakina/budget-tracker/actions/runs/49233859497 — success
- `main` after merging PR #1: https://github.com/iravelmakina/budget-tracker/actions/runs/49234464132 — success, coverage 95.29% (546/573), gate 50% passed
- `main` after merging PR #3 (Core Data), `c62409c`: https://github.com/iravelmakina/budget-tracker/actions/runs/49239846864 — success, 40 unit + 2 UI tests, coverage 94.92% (878/925)
- `main` after merging PR #4 (Settings), `983c481`: https://github.com/iravelmakina/budget-tracker/actions/runs/49245204501 — success

Every CI run prints its coverage report in the log and on the run summary page, so later runs are their own evidence.
Add new files here only when they back a worklog entry, and remove local paths, emails and tokens before committing.
