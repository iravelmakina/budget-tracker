# Budget Tracker — team final project (SE250 Apple Platform Development, KSE)

Four students build one iOS app. This file is the shared, short guide for every agent working in this repo. Keep it short and stable: feature-specific notes go in a `NOTES.md` inside that feature's folder, owned by that feature's author, so four people don't edit one file at once.

Details of the task, rubric, team split and what the teacher expects: `.context/final_project_task.md` (gitignored; course materials and lecture transcripts are in `.context/`).

## Non-negotiables (from the task and rubric)
- **UIKit** screens, built in code. No SwiftUI, no Swift Charts.
- **MVVM + Coordinator.** View controllers don't navigate and don't talk to persistence; view models don't import UIKit.
- **Layers, dependencies only downwards:** `App` (composition root: DI container, coordinators, wiring) knows everything; `Features/*` see only `Core` (models, repository protocols, utilities) and `DesignSystem`; `Data` (Core Data, settings, repositories) implements `Core` and is known only to `App`. Features never touch Core Data or URLSession types.
- UI updates only on the main thread; heavy work off it. `[weak self]` in escaping closures and Combine sinks; delegates `weak`; coordinators must not retain child controllers in cycles. Show deallocation in tests where it matters.
- Tests for core logic plus UI tests for key flows; target **≥ 50% coverage**, reported by CI.
- Money is `Decimal`, never `Double`.

## Verification
```bash
xcodebuild -project BudgetTracker.xcodeproj -scheme BudgetTracker -destination 'platform=iOS Simulator,name=iPhone 17' -enableCodeCoverage YES test
```
Use whatever simulator name exists locally if "iPhone 17" is missing, but keep README and CI consistent. A local pass is not proof CI passed.

## Team workflow
- One branch per person/feature, small PRs into `main`. Don't reformat or rename other people's files.
- Shared contracts (`Core` models and repository protocols) change only through the infrastructure owner (Iryna), announced in the team chat, because everyone compiles against them.
- Every agent task is logged in `AGENT_WORKLOG.md` (who, task, output reviewed, decision, exact command and real result). Never invent results.
- Never commit `.context/`, DerivedData, secrets or API keys.
