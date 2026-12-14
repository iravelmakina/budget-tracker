import Combine
import Foundation

/// The category list with this month's budget for each one (owner: Kristina).
@MainActor
final class CategoriesViewModel {
    struct Row: Equatable, Identifiable {
        let id: UUID
        let name: String
        let iconName: String
        let colorHex: String
        /// "₴2,080.70 of ₴6,000" with a budget, "₴420 spent, no limit" without one.
        let detailText: String
        /// `nil` when the category has no monthly limit.
        let budget: BudgetSummary?
    }

    @Published private(set) var rows: [Row] = []
    /// "5 categories, 3 with a monthly budget"
    @Published private(set) var summary = ""
    /// Set when a delete fails; the view shows it and calls `errorShown()`.
    @Published private(set) var errorMessage: String?

    /// Set by the coordinator.
    var onAddCategory: (() -> Void)?
    var onSelectCategory: ((UUID) -> Void)?
    var onEditCategory: ((UUID) -> Void)?

    private let categoryRepository: CategoryRepository
    private let calculator: BudgetCalculator
    private let now: () -> Date
    private let moneyText: MoneyText
    private var latest: (transactions: [Transaction], categories: [Category], currencyCode: String) = ([], [], "")
    private var cancellables = Set<AnyCancellable>()

    init(
        categoryRepository: CategoryRepository,
        transactionRepository: TransactionRepository,
        settingsRepository: SettingsRepository,
        calculator: BudgetCalculator = BudgetCalculator(),
        now: @escaping () -> Date = Date.init,
        moneyText: MoneyText = MoneyText()
    ) {
        self.categoryRepository = categoryRepository
        self.calculator = calculator
        self.now = now
        self.moneyText = moneyText

        Publishers.CombineLatest3(
            transactionRepository.changes,
            categoryRepository.changes,
            settingsRepository.baseCurrencyChanges
        )
        .sink { [weak self] transactions, categories, currencyCode in
            self?.latest = (transactions, categories, currencyCode)
            self?.rebuild()
        }
        .store(in: &cancellables)
    }

    /// Recomputes with the current date, e.g. when the screen appears on the first day of a new month.
    func refresh() {
        rebuild()
    }

    func addTapped() {
        onAddCategory?()
    }

    func select(id: UUID) {
        onSelectCategory?(id)
    }

    func edit(id: UUID) {
        onEditCategory?(id)
    }

    func deleteConfirmationMessage(for id: UUID) -> String {
        let name = latest.categories.first { $0.id == id }?.name ?? "This category"
        let count = latest.transactions.filter { $0.categoryID == id }.count
        return CategoryDeletionText.message(name: name, transactionCount: count)
    }

    /// Call only after the user confirmed.
    func delete(id: UUID) {
        do {
            try categoryRepository.delete(id: id)
        } catch {
            errorMessage = "Couldn't delete the category: \(error.localizedDescription)"
        }
    }

    func errorShown() {
        errorMessage = nil
    }

    private func rebuild() {
        let (transactions, categories, currencyCode) = latest
        let date = now()

        rows = categories.map { category in
            let budget = calculator
                .status(for: category, transactions: transactions, monthOf: date, currencyCode: currencyCode)
                .map { BudgetSummary(status: $0, currencyCode: currencyCode, moneyText: moneyText) }
            let detailText: String
            if let budget {
                detailText = budget.amountsText
            } else {
                let spent = calculator.spent(in: category.id, transactions: transactions, monthOf: date, currencyCode: currencyCode)
                detailText = "\(moneyText.display(spent, currencyCode: currencyCode)) spent, no limit"
            }
            return Row(
                id: category.id,
                name: category.name,
                iconName: category.iconName,
                colorHex: category.colorHex,
                detailText: detailText,
                budget: budget
            )
        }

        let withBudget = categories.filter { $0.monthlyLimit != nil }.count
        let noun = categories.count == 1 ? "category" : "categories"
        summary = "\(categories.count) \(noun), \(withBudget) with a monthly budget"
    }
}
