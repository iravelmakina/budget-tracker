import Combine
import Foundation

enum TransactionFormResult: Equatable {
    case saved
    case deleted
    case cancelled
}

@MainActor
final class TransactionFormViewModel {
    enum Mode {
        case add
        case edit(Transaction)
    }

    static let noteLimit = 100

    @Published private(set) var type: TransactionType
    @Published private(set) var amountText: String
    @Published private(set) var category: Category?
    @Published private(set) var date: Date
    @Published private(set) var note: String
    @Published private(set) var categories: [Category] = []
    @Published private(set) var amountError: String?
    @Published private(set) var isSaveEnabled = false
    @Published private(set) var isSaving = false
    @Published private(set) var hasUnsavedChanges = false
    @Published private(set) var errorMessage: String?

    let title: String
    let isEditing: Bool
    let currencyCode: String
    let currencySymbol: String
    let maximumDate: Date

    var onFinish: ((TransactionFormResult) -> Void)?
    var onSelectCategory: ((Category?) -> Void)?

    private let editedTransaction: Transaction?
    private let transactionRepository: TransactionRepository
    private let parser: AmountParser
    private let runner: BackgroundRunner
    private var pendingCategoryID: UUID?
    private var cancellables = Set<AnyCancellable>()

    init(
        mode: Mode,
        transactionRepository: TransactionRepository,
        categoryRepository: CategoryRepository,
        settingsRepository: SettingsRepository,
        dateProvider: DateProvider,
        parser: AmountParser = AmountParser(),
        locale: Locale = .current,
        runner: BackgroundRunner = BackgroundRunner()
    ) {
        let now = dateProvider.now
        let edited: Transaction?
        let initialDate: Date
        let currency: String
        switch mode {
        case .add:
            edited = nil
            type = .expense
            amountText = ""
            initialDate = now
            note = ""
            currency = settingsRepository.baseCurrencyCode
            title = String(localized: "New Transaction", comment: "Transaction form title")
        case .edit(let transaction):
            edited = transaction
            type = transaction.type
            amountText = AmountParser.editingText(for: transaction.amount, locale: locale)
            initialDate = transaction.date
            note = transaction.note
            currency = transaction.currencyCode
            title = String(localized: "Edit Transaction", comment: "Transaction form title")
        }
        editedTransaction = edited
        isEditing = edited != nil
        pendingCategoryID = edited?.categoryID
        date = initialDate
        maximumDate = max(now, initialDate)
        currencyCode = currency
        currencySymbol = MoneyFormatter(locale: locale).currencySymbol(for: currency)
        self.transactionRepository = transactionRepository
        self.parser = parser
        self.runner = runner

        categoryRepository.changes
            .sink { [weak self] categories in
                self?.categoriesChanged(categories)
            }
            .store(in: &cancellables)

        bindValidation()
    }

    deinit {
        #if DEBUG
        print("deinit \(Self.self)")
        #endif
    }

    func typeChanged(_ type: TransactionType) {
        self.type = type
    }

    func amountChanged(_ text: String) {
        amountText = text
        amountError = Self.message(for: parser.parse(text))
    }

    func dateChanged(_ date: Date) {
        self.date = min(date, maximumDate)
    }

    func noteChanged(_ text: String) {
        note = String(text.prefix(Self.noteLimit))
    }

    func canChangeAmount(to text: String) -> Bool {
        parser.isAcceptableInput(text)
    }

    func canChangeNote(to text: String) -> Bool {
        text.count <= Self.noteLimit
    }

    func didTapCategory() {
        onSelectCategory?(category)
    }

    func didSelectCategory(_ category: Category) {
        self.category = category
    }

    func save() {
        guard isSaveEnabled, case .success(let amount) = parser.parse(amountText), let category else { return }
        let transaction = Transaction(
            id: editedTransaction?.id ?? UUID(),
            amount: amount,
            currencyCode: currencyCode,
            type: type,
            categoryID: category.id,
            date: date,
            note: note.trimmingCharacters(in: .whitespacesAndNewlines)
        )
        let repository = transactionRepository
        let isEditing = isEditing
        isSaving = true
        runner.run({
            if isEditing {
                try repository.update(transaction)
            } else {
                try repository.add(transaction)
            }
        }, completion: { [weak self] result in
            self?.finish(result, as: .saved)
        })
    }

    func delete() {
        guard let id = editedTransaction?.id, !isSaving else { return }
        let repository = transactionRepository
        isSaving = true
        runner.run({ try repository.delete(id: id) }, completion: { [weak self] result in
            self?.finish(result, as: .deleted)
        })
    }

    func cancel() {
        onFinish?(.cancelled)
    }

    func didDismissError() {
        errorMessage = nil
    }

    private struct Draft: Equatable {
        let type: TransactionType
        let amount: Result<Decimal, AmountValidationError>
        let categoryID: UUID?
        let date: Date
        let note: String
    }

    private func bindValidation() {
        Publishers.CombineLatest3($amountText, $category, $isSaving)
            .map { [parser] text, category, isSaving in
                guard case .success = parser.parse(text) else { return false }
                return category != nil && !isSaving
            }
            .removeDuplicates()
            .assign(to: &$isSaveEnabled)

        let initial = Draft(
            type: type,
            amount: parser.parse(amountText),
            categoryID: editedTransaction?.categoryID,
            date: date,
            note: note.trimmingCharacters(in: .whitespacesAndNewlines)
        )
        Publishers.CombineLatest(
            Publishers.CombineLatest3($type, $amountText, $category),
            Publishers.CombineLatest($date, $note)
        )
        .map { [parser] fields, dateAndNote in
            Draft(
                type: fields.0,
                amount: parser.parse(fields.1),
                categoryID: fields.2?.id,
                date: dateAndNote.0,
                note: dateAndNote.1.trimmingCharacters(in: .whitespacesAndNewlines)
            ) != initial
        }
        .removeDuplicates()
        .assign(to: &$hasUnsavedChanges)
    }

    private func categoriesChanged(_ categories: [Category]) {
        self.categories = categories
        if let id = category?.id ?? pendingCategoryID {
            category = categories.first { $0.id == id }
            if category != nil { pendingCategoryID = nil }
        }
    }

    private func finish(_ result: Result<Void, Error>, as success: TransactionFormResult) {
        isSaving = false
        switch result {
        case .success:
            onFinish?(success)
        case .failure(let error):
            errorMessage = error.localizedDescription
        }
    }

    private static func message(for result: Result<Decimal, AmountValidationError>) -> String? {
        switch result {
        case .success:
            return nil
        case .failure(.empty), .failure(.notPositive):
            return String(localized: "Enter an amount greater than 0", comment: "Amount validation")
        case .failure(.tooManyFractionDigits):
            return String(localized: "Use up to 2 decimal places", comment: "Amount validation")
        case .failure(.tooLarge):
            return String(localized: "The amount is too large", comment: "Amount validation")
        case .failure(.invalidCharacters), .failure(.negative), .failure(.multipleSeparators):
            return String(localized: "Enter a valid amount", comment: "Amount validation")
        }
    }
}
