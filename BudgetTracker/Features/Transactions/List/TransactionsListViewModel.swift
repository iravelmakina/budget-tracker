import Combine
import Foundation

@MainActor
final class TransactionsListViewModel {
    enum EmptyKind: Equatable {
        case noTransactions
        case noExpenses
        case noIncome
    }

    enum State: Equatable {
        case loading
        case empty(EmptyKind)
        case content([TransactionSection])
    }

    @Published private(set) var state: State = .loading
    @Published private(set) var filter: TransactionFilter = .all
    @Published private(set) var errorMessage: String?

    var deleteSucceeded: AnyPublisher<Void, Never> {
        deleteSucceededSubject.eraseToAnyPublisher()
    }

    var onAddTransaction: (() -> Void)?
    var onEditTransaction: ((Transaction) -> Void)?

    private let transactionRepository: TransactionRepository
    private let runner: BackgroundRunner
    private let deleteSucceededSubject = PassthroughSubject<Void, Never>()
    private var cancellables = Set<AnyCancellable>()

    init(
        transactionRepository: TransactionRepository,
        categoryRepository: CategoryRepository,
        grouper: TransactionGrouper,
        groupingQueue: DispatchQueue = DispatchQueue(label: "ua.kse.BudgetTracker.transactions.grouping", qos: .userInitiated),
        runner: BackgroundRunner = BackgroundRunner()
    ) {
        self.transactionRepository = transactionRepository
        self.runner = runner

        Publishers.CombineLatest3(transactionRepository.changes, categoryRepository.changes, $filter)
            .receive(on: groupingQueue)
            .map { transactions, categories, filter in
                Self.makeState(
                    sections: grouper.sections(for: transactions, categories: categories, filter: filter),
                    filter: filter,
                    hasTransactions: !transactions.isEmpty
                )
            }
            .receive(on: DispatchQueue.main)
            .sink { [weak self] state in
                self?.state = state
            }
            .store(in: &cancellables)
    }

    deinit {
        #if DEBUG
        print("deinit \(Self.self)")
        #endif
    }

    func didSelectFilter(_ filter: TransactionFilter) {
        guard filter != self.filter else { return }
        self.filter = filter
    }

    func didTapAdd() {
        onAddTransaction?()
    }

    func didSelectTransaction(id: UUID) {
        guard case .content(let sections) = state,
              let row = sections.lazy.flatMap(\.rows).first(where: { $0.id == id }) else { return }
        onEditTransaction?(row.transaction)
    }

    func didDelete(id: UUID) {
        let repository = transactionRepository
        runner.run({ try repository.delete(id: id) }) { [weak self] result in
            switch result {
            case .success:
                self?.deleteSucceededSubject.send()
            case .failure(let error):
                self?.errorMessage = error.localizedDescription
            }
        }
    }

    func didDismissError() {
        errorMessage = nil
    }

    nonisolated private static func makeState(
        sections: [TransactionSection],
        filter: TransactionFilter,
        hasTransactions: Bool
    ) -> State {
        guard sections.isEmpty else { return .content(sections) }
        guard hasTransactions else { return .empty(.noTransactions) }
        switch filter {
        case .all: return .empty(.noTransactions)
        case .expenses: return .empty(.noExpenses)
        case .income: return .empty(.noIncome)
        }
    }
}
