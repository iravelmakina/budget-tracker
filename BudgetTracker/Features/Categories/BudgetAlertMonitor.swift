import Combine
import Foundation

/// Watches spending and sends a notification when a category crosses 80% or 100% of its monthly limit.
///
/// It runs for the whole app session (`CategoriesCoordinator` keeps it), not only while the Categories tab is open,
/// because spending is added on the Transactions tab.
///
/// Rules:
/// - Only a *crossing* notifies: the levels seen at launch are the baseline, so a budget that was already over
///   doesn't notify on every launch.
/// - Each threshold notifies once per category and month. Going from under 80% straight past 100% sends only the 100% one.
/// - A new month starts from zero, so the same category can notify again next month.
/// - If the level drops (a transaction deleted, the limit raised) and later rises again, it notifies again.
@MainActor
final class BudgetAlertMonitor {
    private struct Key: Hashable {
        let categoryID: UUID
        let month: Date
    }

    /// The last scheduling work started, so tests can wait for it. Scheduling itself runs off the main actor's way.
    private(set) var lastSchedulingTask: Task<Void, Never>?

    private let notifier: BudgetNotificationScheduling
    private let calculator: BudgetCalculator
    private let now: () -> Date
    private let moneyText: MoneyText
    /// `nil` until the first evaluation, which only records the baseline.
    private var lastLevels: [Key: BudgetLevel]?
    private var cancellables = Set<AnyCancellable>()

    init(
        transactionRepository: TransactionRepository,
        categoryRepository: CategoryRepository,
        settingsRepository: SettingsRepository,
        notifier: BudgetNotificationScheduling,
        calculator: BudgetCalculator = BudgetCalculator(),
        now: @escaping () -> Date = Date.init,
        moneyText: MoneyText = MoneyText()
    ) {
        self.notifier = notifier
        self.calculator = calculator
        self.now = now
        self.moneyText = moneyText

        // Every publisher sends its current value on subscribe, so the baseline is recorded right here.
        Publishers.CombineLatest3(
            transactionRepository.changes,
            categoryRepository.changes,
            settingsRepository.baseCurrencyChanges
        )
        .sink { [weak self] transactions, categories, currencyCode in
            self?.process(transactions: transactions, categories: categories, currencyCode: currencyCode)
        }
        .store(in: &cancellables)
    }

    /// Works out which alerts the new data calls for and remembers the levels for next time.
    /// Internal so tests can check the decisions without waiting for notifications.
    func evaluate(transactions: [Transaction], categories: [Category], currencyCode: String) -> [BudgetAlert] {
        let date = now()
        guard let month = calculator.calendar.dateInterval(of: .month, for: date)?.start else { return [] }

        var levels: [Key: BudgetLevel] = [:]
        var alerts: [BudgetAlert] = []
        for category in categories {
            guard let status = calculator.status(
                for: category, transactions: transactions, monthOf: date, currencyCode: currencyCode
            ) else { continue }
            let key = Key(categoryID: category.id, month: month)
            levels[key] = status.level

            guard let lastLevels else { continue } // first run: baseline only
            // A category seen for the first time this month (new month, new limit) starts from "under".
            let previous = lastLevels[key] ?? .underLimit
            if status.level > previous {
                alerts.append(makeAlert(for: category, status: status, month: month, currencyCode: currencyCode))
            }
        }
        lastLevels = levels
        return alerts
    }

    private func process(transactions: [Transaction], categories: [Category], currencyCode: String) {
        let alerts = evaluate(transactions: transactions, categories: categories, currencyCode: currencyCode)
        guard !alerts.isEmpty else { return }
        // Captures the notifier, not `self`: the work is short and doesn't need the monitor to stay alive.
        let notifier = self.notifier
        lastSchedulingTask = Task {
            for alert in alerts {
                await notifier.schedule(alert)
            }
        }
    }

    private func makeAlert(for category: Category, status: BudgetStatus, month: Date, currencyCode: String) -> BudgetAlert {
        let spent = moneyText.display(status.spent, currencyCode: currencyCode)
        let limit = moneyText.display(status.limit, currencyCode: currencyCode)
        let title: String
        let body: String
        switch status.level {
        case .limitReached where status.isOverspent:
            title = "\(category.name): over budget"
            body = "You've spent \(spent) of \(limit) this month, "
                + "\(moneyText.display(status.overspent, currencyCode: currencyCode)) over."
        case .limitReached:
            title = "\(category.name): budget used up"
            body = "You've spent all \(limit) for this month."
        case .nearLimit, .underLimit:
            title = "\(category.name): \(moneyText.percent(status.usedPercent ?? 0)) of budget used"
            body = "You've spent \(spent) of \(limit) this month. "
                + "\(moneyText.display(status.remaining, currencyCode: currencyCode)) left."
        }
        return BudgetAlert(categoryID: category.id, level: status.level, month: month, title: title, body: body)
    }
}
