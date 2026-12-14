import Combine
import Foundation

/// One category's monthly budget: this month's progress and the limit setting (owner: Kristina).
@MainActor
final class CategoryBudgetViewModel {
    struct State: Equatable {
        let name: String
        let iconName: String
        let colorHex: String
        /// "December 2026"
        let monthTitle: String
        /// "₴420 spent this month"
        let spentText: String
        let currencyCode: String
        /// `nil` when there is no monthly limit.
        let budget: BudgetSummary?
    }

    @Published private(set) var state: State?
    /// What is in the limit field. The view sets it with `setLimitInput(_:)`.
    @Published private(set) var limitInput = ""
    /// Shown under the limit field when the text isn't an amount.
    @Published private(set) var limitError: String?
    /// Set when saving or deleting fails.
    @Published private(set) var errorMessage: String?

    /// Set by the coordinator.
    var onEdit: ((UUID) -> Void)?
    /// The category is gone (deleted here or elsewhere): close the screen.
    var onClose: (() -> Void)?

    /// The last permission request started, so tests can wait for it.
    private(set) var authorizationTask: Task<Void, Never>?

    let categoryID: UUID
    private let categoryRepository: CategoryRepository
    private let notifier: BudgetNotificationScheduling
    private let calculator: BudgetCalculator
    private let now: () -> Date
    private let moneyText: MoneyText
    private var category: Category?
    private var transactions: [Transaction] = []
    private var currencyCode = ""
    private var didClose = false
    private var cancellables = Set<AnyCancellable>()

    init(
        categoryID: UUID,
        categoryRepository: CategoryRepository,
        transactionRepository: TransactionRepository,
        settingsRepository: SettingsRepository,
        notifier: BudgetNotificationScheduling,
        calculator: BudgetCalculator = BudgetCalculator(),
        now: @escaping () -> Date = Date.init,
        moneyText: MoneyText = MoneyText()
    ) {
        self.categoryID = categoryID
        self.categoryRepository = categoryRepository
        self.notifier = notifier
        self.calculator = calculator
        self.now = now
        self.moneyText = moneyText

        Publishers.CombineLatest3(
            transactionRepository.changes,
            categoryRepository.changes,
            settingsRepository.baseCurrencyChanges
        )
        .sink { [weak self] transactions, categories, currencyCode in
            guard let self else { return }
            let previousLimit = self.category?.monthlyLimit
            let isFirstValue = self.category == nil
            self.transactions = transactions
            self.currencyCode = currencyCode
            self.category = categories.first { $0.id == categoryID }
            // Fill the field once, and again only if the limit changed somewhere else, so typing isn't overwritten.
            if isFirstValue || previousLimit != self.category?.monthlyLimit {
                self.limitInput = self.category?.monthlyLimit.map(moneyText.editable) ?? ""
            }
            self.rebuild()
        }
        .store(in: &cancellables)
    }

    var hasLimit: Bool { category?.monthlyLimit != nil }

    func refresh() {
        rebuild()
    }

    func setLimitInput(_ text: String) {
        limitInput = text
        limitError = nil
    }

    /// Saves the typed limit. Zero is allowed: it means "don't spend anything here".
    /// Also asks for notification permission, because a limit is what the 80% / 100% alerts are about.
    func saveLimit() {
        guard var category else { return }
        guard let limit = moneyText.parse(limitInput) else {
            limitError = "Enter an amount like 1500 or 1500.50."
            return
        }
        category.monthlyLimit = limit
        guard persist(category) else { return }
        limitInput = moneyText.editable(limit)

        let notifier = self.notifier
        authorizationTask = Task {
            _ = await notifier.requestAuthorization()
        }
    }

    func removeLimit() {
        guard var category, category.monthlyLimit != nil else { return }
        category.monthlyLimit = nil
        if persist(category) {
            limitInput = ""
            limitError = nil
        }
    }

    func editTapped() {
        onEdit?(categoryID)
    }

    var deleteConfirmationMessage: String {
        let count = transactions.filter { $0.categoryID == categoryID }.count
        return CategoryDeletionText.message(name: category?.name ?? "This category", transactionCount: count)
    }

    /// Call only after the user confirmed. The screen closes when the repository reports the category gone.
    func delete() {
        do {
            try categoryRepository.delete(id: categoryID)
        } catch {
            errorMessage = "Couldn't delete the category: \(error.localizedDescription)"
        }
    }

    func errorShown() {
        errorMessage = nil
    }

    private func persist(_ category: Category) -> Bool {
        do {
            try categoryRepository.update(category)
            return true
        } catch {
            errorMessage = "Couldn't save the limit: \(error.localizedDescription)"
            return false
        }
    }

    private func rebuild() {
        guard let category else {
            state = nil
            // Deleted here, by "Clear all data", or never existed: there is nothing to show.
            if !didClose {
                didClose = true
                onClose?()
            }
            return
        }
        let date = now()
        let spent = calculator.spent(in: category.id, transactions: transactions, monthOf: date, currencyCode: currencyCode)
        let budget = calculator
            .status(for: category, transactions: transactions, monthOf: date, currencyCode: currencyCode)
            .map { BudgetSummary(status: $0, currencyCode: currencyCode, moneyText: moneyText) }
        state = State(
            name: category.name,
            iconName: category.iconName,
            colorHex: category.colorHex,
            monthTitle: date.formatted(
                Date.FormatStyle(date: .omitted, time: .omitted, locale: moneyText.locale, calendar: calculator.calendar)
                    .month(.wide).year()
            ),
            spentText: "\(moneyText.display(spent, currencyCode: currencyCode)) spent this month",
            currencyCode: currencyCode,
            budget: budget
        )
    }
}
