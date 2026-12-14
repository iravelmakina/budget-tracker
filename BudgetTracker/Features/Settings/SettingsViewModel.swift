import Combine
import Foundation

/// Settings screen (owner: Iryna): base currency, exchange rates and "Clear all data".
@MainActor
final class SettingsViewModel {
    /// One exchange-rate row: what one unit of `code` costs in the base currency.
    struct RateRow: Equatable {
        let code: String
        /// "1 USD"
        let title: String
        /// "45.3354 UAH"
        let value: String
    }

    enum RatesState: Equatable {
        case loading
        /// `source` names the provider and the day, e.g. "National Bank of Ukraine, 15 Dec 2026".
        case loaded(rows: [RateRow], source: String)
        case failed(message: String)
    }

    @Published private(set) var baseCurrencyCode: String
    @Published private(set) var ratesState: RatesState = .loading
    /// True while a rates request runs (also on pull-to-refresh, while the old rows stay visible).
    @Published private(set) var isLoadingRates = false
    @Published private(set) var transactionCount = 0
    @Published private(set) var categoryCount = 0
    /// Set when clearing fails; the view shows it and calls `errorShown()`.
    @Published private(set) var errorMessage: String?

    /// Set by the coordinator: opens the currency picker.
    var onSelectBaseCurrency: (() -> Void)?

    private let transactionRepository: TransactionRepository
    private let categoryRepository: CategoryRepository
    private let exchangeRateService: ExchangeRateService
    private let rateCodes: [String]
    private let locale: Locale
    private var rates: ExchangeRates?
    private var ratesRequest: AnyCancellable?
    private var cancellables = Set<AnyCancellable>()

    init(
        transactionRepository: TransactionRepository,
        categoryRepository: CategoryRepository,
        settingsRepository: SettingsRepository,
        exchangeRateService: ExchangeRateService,
        rateCodes: [String] = CurrencyPickerViewModel.supportedCodes,
        locale: Locale = .current
    ) {
        self.transactionRepository = transactionRepository
        self.categoryRepository = categoryRepository
        self.exchangeRateService = exchangeRateService
        self.rateCodes = rateCodes
        self.locale = locale
        baseCurrencyCode = settingsRepository.baseCurrencyCode

        settingsRepository.baseCurrencyChanges
            .sink { [weak self] code in
                self?.baseCurrencyCode = code
                self?.showRates() // the rows are prices in the base currency
            }
            .store(in: &cancellables)
        transactionRepository.changes
            .sink { [weak self] transactions in self?.transactionCount = transactions.count }
            .store(in: &cancellables)
        categoryRepository.changes
            .sink { [weak self] categories in self?.categoryCount = categories.count }
            .store(in: &cancellables)
        loadRates()
    }

    /// Asks for rates; also used by pull-to-refresh. Old rows stay on screen until new ones arrive.
    func loadRates() {
        isLoadingRates = true
        if rates == nil {
            ratesState = .loading
        }
        ratesRequest = exchangeRateService.latestRates()
            .sink(
                receiveCompletion: { [weak self] completion in
                    guard let self else { return }
                    self.isLoadingRates = false
                    // Keep showing earlier rates if a refresh fails; show the error only if there are none.
                    if case .failure(let error) = completion, self.rates == nil {
                        self.ratesState = .failed(message: error.localizedDescription)
                    }
                },
                receiveValue: { [weak self] rates in
                    self?.rates = rates
                    self?.showRates()
                }
            )
    }

    private func showRates() {
        guard let rates else { return }
        let base = baseCurrencyCode
        let rows = rateCodes.filter { $0 != base }.compactMap { code -> RateRow? in
            guard let price = rates.price(of: code, in: base) else { return nil }
            return RateRow(code: code, title: "1 \(code)", value: "\(format(price)) \(base)")
        }
        ratesState = .loaded(rows: rows, source: "National Bank of Ukraine, \(format(rates.date))")
    }

    /// Up to 4 decimals: enough for "1 PLN = 0.2410 USD" and for NBU's own precision.
    private func format(_ price: Decimal) -> String {
        let formatter = NumberFormatter()
        formatter.locale = locale
        formatter.numberStyle = .decimal
        formatter.minimumFractionDigits = 2
        formatter.maximumFractionDigits = 4
        return formatter.string(from: NSDecimalNumber(decimal: price)) ?? "\(price)"
    }

    /// NBU rates are set for a Kyiv calendar day.
    private func format(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.timeZone = TimeZone(identifier: "Europe/Kyiv")
        formatter.dateStyle = .medium
        formatter.timeStyle = .none
        return formatter.string(from: date)
    }

    var storedDataText: String {
        "\(transactionCount) transactions, \(categoryCount) categories"
    }

    var canClearData: Bool {
        transactionCount > 0 || categoryCount > 0
    }

    /// Text for the confirmation alert, so the user sees exactly what will be deleted.
    var clearDataConfirmationMessage: String {
        "This deletes \(storedDataText) from this device. It can't be undone."
    }

    func baseCurrencyTapped() {
        onSelectBaseCurrency?()
    }

    /// Call only after the user confirmed. Transactions go first, so none is left pointing at a deleted category.
    func clearAllData() {
        do {
            try transactionRepository.deleteAll()
            try categoryRepository.deleteAll()
        } catch {
            errorMessage = "Couldn't clear data: \(error.localizedDescription)"
        }
    }

    func errorShown() {
        errorMessage = nil
    }
}
