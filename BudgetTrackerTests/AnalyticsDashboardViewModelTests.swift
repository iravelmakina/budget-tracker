import Combine
import XCTest
@testable import BudgetTracker

@MainActor
final class AnalyticsDashboardViewModelTests: XCTestCase {
    private var calendar: Calendar!
    private var now: Date!
    private var cancellables = Set<AnyCancellable>()

    override func setUp() {
        super.setUp()
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Kyiv")!
        self.calendar = calendar
        now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 14, hour: 12))!
    }

    override func tearDown() {
        cancellables.removeAll()
        super.tearDown()
    }

    private func date(_ year: Int, _ month: Int, _ day: Int) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12))!
    }

    private func makeViewModel(
        transactions: InMemoryTransactionRepository = InMemoryTransactionRepository(),
        categories: InMemoryCategoryRepository = InMemoryCategoryRepository(),
        settings: InMemorySettingsRepository = InMemorySettingsRepository(),
        rates: ExchangeRateService? = nil,
        queue: DispatchQueue = DispatchQueue(label: "test.analytics.aggregation")
    ) -> AnalyticsDashboardViewModel {
        let now = self.now!
        return AnalyticsDashboardViewModel(
            transactionRepository: transactions,
            categoryRepository: categories,
            settingsRepository: settings,
            exchangeRateService: rates,
            aggregationQueue: queue,
            now: { now },
            calendar: calendar,
            locale: Locale(identifier: "en_US")
        )
    }

    @discardableResult
    private func waitForContent(
        of viewModel: AnalyticsDashboardViewModel,
        timeout: TimeInterval = 2,
        where predicate: @escaping (AnalyticsContent) -> Bool = { _ in true }
    ) -> AnalyticsContent? {
        let expectation = expectation(description: "content")
        var result: AnalyticsContent?
        viewModel.$content
            .compactMap { $0 }
            .first(where: predicate)
            .sink { content in
                result = content
                expectation.fulfill()
            }
            .store(in: &cancellables)
        wait(for: [expectation], timeout: timeout)
        return result
    }

    private func plain(_ text: String?) -> String? {
        text?.replacingOccurrences(of: "\u{00A0}", with: " ")
    }

    func testContentIsComputedOffTheMainThreadAndDeliveredOnMain() {
        let viewModel = makeViewModel(transactions: InMemoryTransactionRepository(seed: [
            Transaction(amount: 100, currencyCode: "UAH", type: .expense, categoryID: UUID(), date: date(2026, 12, 2))
        ]))
        XCTAssertNil(viewModel.content)

        var deliveredOnMain = false
        let expectation = expectation(description: "delivered")
        viewModel.$content
            .compactMap { $0 }
            .first()
            .sink { _ in
                deliveredOnMain = Thread.isMainThread
                expectation.fulfill()
            }
            .store(in: &cancellables)
        wait(for: [expectation], timeout: 2)

        XCTAssertTrue(deliveredOnMain)
        XCTAssertEqual(plain(viewModel.content?.expensesText), "UAH 100.00")
    }

    func testAggregationRunsOnTheInjectedQueue() {
        let queue = DispatchQueue(label: "test.analytics.suspended")
        queue.suspend()
        let viewModel = makeViewModel(queue: queue)

        let stillEmpty = expectation(description: "nothing while the queue is suspended")
        stillEmpty.isInverted = true
        viewModel.$content.compactMap { $0 }.sink { _ in stillEmpty.fulfill() }.store(in: &cancellables)
        wait(for: [stillEmpty], timeout: 0.3)
        XCTAssertNil(viewModel.content)

        queue.resume()

        XCTAssertNotNil(waitForContent(of: viewModel))
    }

    func testStartsOnCurrentMonthAndCannotGoIntoTheFuture() {
        let viewModel = makeViewModel()

        let firstOfDecember = calendar.date(from: DateComponents(year: 2026, month: 12, day: 1))!
        XCTAssertEqual(viewModel.selectedMonth, firstOfDecember)
        XCTAssertFalse(viewModel.canGoForward)

        viewModel.showNextMonth()

        XCTAssertEqual(viewModel.selectedMonth, firstOfDecember)
        XCTAssertEqual(waitForContent(of: viewModel)?.monthTitle, "December 2026")
    }

    func testSwitchingMonthsRecomputesTheDashboard() throws {
        let transactions = InMemoryTransactionRepository(seed: [
            Transaction(amount: 300, currencyCode: "UAH", type: .expense, categoryID: UUID(), date: date(2026, 11, 20)),
            Transaction(amount: 100, currencyCode: "UAH", type: .expense, categoryID: UUID(), date: date(2026, 12, 2))
        ])
        let viewModel = makeViewModel(transactions: transactions)
        waitForContent(of: viewModel) { $0.monthTitle == "December 2026" }

        viewModel.showPreviousMonth()
        let november = try XCTUnwrap(waitForContent(of: viewModel) { $0.monthTitle == "November 2026" })
        XCTAssertEqual(plain(november.expensesText), "UAH 300.00")
        XCTAssertTrue(november.canGoForward)
        XCTAssertTrue(viewModel.canGoForward)

        viewModel.showNextMonth()
        let december = try XCTUnwrap(waitForContent(of: viewModel) { $0.monthTitle == "December 2026" })
        XCTAssertEqual(plain(december.expensesText), "UAH 100.00")
        XCTAssertFalse(december.canGoForward)

        viewModel.showPreviousMonth()
        viewModel.showPreviousMonth()
        waitForContent(of: viewModel) { $0.monthTitle == "October 2026" }
        viewModel.showCurrentMonth()
        XCTAssertNotNil(waitForContent(of: viewModel) { $0.monthTitle == "December 2026" })
    }

    func testRepositoryAndCurrencyChangesUpdateTheDashboard() throws {
        let transactions = InMemoryTransactionRepository()
        let settings = InMemorySettingsRepository()
        let viewModel = makeViewModel(transactions: transactions, settings: settings)
        waitForContent(of: viewModel) { $0.emptyText == "No records in December" }

        try transactions.add(Transaction(amount: 250, currencyCode: "UAH", type: .income, categoryID: UUID(), date: now))
        try transactions.add(Transaction(amount: 40, currencyCode: "EUR", type: .expense, categoryID: UUID(), date: now))
        let withIncome = try XCTUnwrap(waitForContent(of: viewModel) { $0.incomeText.contains("250") && $0.skippedText != nil })
        XCTAssertEqual(withIncome.skippedText, "1 record in another currency is not counted: no exchange rate for it.")

        settings.setBaseCurrency("EUR")
        let inEuro = try XCTUnwrap(waitForContent(of: viewModel) { $0.expensesText.contains("40") })
        XCTAssertEqual(plain(inEuro.expensesText), "€40.00")
        XCTAssertEqual(inEuro.skippedText, "1 record in another currency is not counted: no exchange rate for it.")
    }

    func testTrendsTappedCallsCoordinatorClosure() {
        let viewModel = makeViewModel()
        var calls = 0
        viewModel.onShowTrends = { calls += 1 }

        viewModel.trendsTapped()

        XCTAssertEqual(calls, 1)
    }

    func testViewModelIsDeallocatedWhileRepositoriesLive() {
        let transactions = InMemoryTransactionRepository()
        let categories = InMemoryCategoryRepository()
        let settings = InMemorySettingsRepository()
        weak var weakViewModel: AnalyticsDashboardViewModel?

        autoreleasepool {
            let viewModel = makeViewModel(transactions: transactions, categories: categories, settings: settings)
            viewModel.onShowTrends = { [weak viewModel] in _ = viewModel }
            waitForContent(of: viewModel)
            cancellables.removeAll()
            weakViewModel = viewModel
        }

        XCTAssertNil(weakViewModel)
    }

    func testOtherCurrenciesAreConvertedOnceRatesArrive() throws {
        let transactions = InMemoryTransactionRepository(seed: [
            Transaction(amount: 100, currencyCode: "UAH", type: .expense, categoryID: UUID(), date: now),
            Transaction(amount: 10, currencyCode: "EUR", type: .expense, categoryID: UUID(), date: now)
        ])
        let rates = ExchangeRates(date: now, uahPerUnit: ["EUR": 48])
        let viewModel = makeViewModel(transactions: transactions, rates: FixedExchangeRateService(rates: rates))

        let converted = try XCTUnwrap(waitForContent(of: viewModel) { $0.convertedText != nil })

        XCTAssertEqual(plain(converted.expensesText), "UAH 580.00")
        XCTAssertNil(converted.skippedText)
    }

    func testFailingRatesKeepTheBaseCurrencyOnlyTotals() throws {
        let transactions = InMemoryTransactionRepository(seed: [
            Transaction(amount: 100, currencyCode: "UAH", type: .expense, categoryID: UUID(), date: now),
            Transaction(amount: 10, currencyCode: "EUR", type: .expense, categoryID: UUID(), date: now)
        ])
        let viewModel = makeViewModel(
            transactions: transactions,
            rates: FixedExchangeRateService(error: .network("offline"))
        )

        let content = try XCTUnwrap(waitForContent(of: viewModel) { $0.skippedText != nil })

        XCTAssertEqual(plain(content.expensesText), "UAH 100.00")
        XCTAssertNil(content.convertedText)
    }
}
