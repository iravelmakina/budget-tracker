import Combine
import Foundation

@MainActor
final class AnalyticsDashboardViewModel {
    @Published private(set) var selectedMonth: Date
    @Published private(set) var content: AnalyticsContent?

    var onShowTrends: (() -> Void)?

    private let service: AnalyticsService
    private let now: () -> Date
    private var cancellables = Set<AnyCancellable>()

    init(
        transactionRepository: TransactionRepository,
        categoryRepository: CategoryRepository,
        settingsRepository: SettingsRepository,
        aggregationQueue: DispatchQueue = DispatchQueue(label: "budgettracker.analytics.aggregation", qos: .userInitiated),
        now: @escaping () -> Date = Date.init,
        calendar: Calendar = .current,
        locale: Locale = .current
    ) {
        let service = AnalyticsService(calendar: calendar)
        self.service = service
        self.now = now
        selectedMonth = service.startOfMonth(now())

        let requests = $selectedMonth
            .map { month in AnalyticsRequest(month: month, currentMonth: service.startOfMonth(now())) }
            .eraseToAnyPublisher()

        Self.contents(
            transactions: transactionRepository.changes,
            categories: categoryRepository.changes,
            currencyCodes: settingsRepository.baseCurrencyChanges,
            requests: requests,
            service: service,
            builder: AnalyticsContentBuilder(calendar: calendar, locale: locale),
            queue: aggregationQueue
        )
        .receive(on: DispatchQueue.main)
        .sink { [weak self] content in
            self?.content = content
        }
        .store(in: &cancellables)
    }

    var canGoForward: Bool {
        selectedMonth < service.startOfMonth(now())
    }

    func showPreviousMonth() {
        selectedMonth = service.month(selectedMonth, offsetBy: -1)
    }

    func showNextMonth() {
        guard canGoForward else { return }
        selectedMonth = service.month(selectedMonth, offsetBy: 1)
    }

    func showCurrentMonth() {
        let current = service.startOfMonth(now())
        guard selectedMonth != current else { return }
        selectedMonth = current
    }

    func trendsTapped() {
        onShowTrends?()
    }

    nonisolated private static func contents(
        transactions: AnyPublisher<[Transaction], Never>,
        categories: AnyPublisher<[Category], Never>,
        currencyCodes: AnyPublisher<String, Never>,
        requests: AnyPublisher<AnalyticsRequest, Never>,
        service: AnalyticsService,
        builder: AnalyticsContentBuilder,
        queue: DispatchQueue
    ) -> AnyPublisher<AnalyticsContent, Never> {
        Publishers.CombineLatest4(transactions, categories, currencyCodes, requests)
            .receive(on: queue)
            .map { transactions, categories, currencyCode, request in
                let report = service.report(
                    for: request.month,
                    transactions: transactions,
                    categories: categories,
                    currencyCode: currencyCode
                )
                return builder.content(for: report, currencyCode: currencyCode, currentMonth: request.currentMonth)
            }
            .removeDuplicates()
            .eraseToAnyPublisher()
    }
}

private struct AnalyticsRequest {
    let month: Date
    let currentMonth: Date
}
