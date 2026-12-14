import Combine
import Foundation

/// Placeholder view model for the transaction list (owner: Kseniia).
/// Pattern to keep: no UIKit import, state exposed as `@Published`, navigation through closures.
@MainActor
final class TransactionsViewModel {
    @Published private(set) var summary = ""

    /// Set by the coordinator. The view model asks to navigate; it never pushes screens itself.
    var onAddTransaction: (() -> Void)?

    private let transactionRepository: TransactionRepository
    private var cancellables = Set<AnyCancellable>()

    init(transactionRepository: TransactionRepository) {
        self.transactionRepository = transactionRepository

        // `[weak self]`: the subscription is stored in `cancellables`, which `self` owns.
        // A strong capture would make self → cancellables → closure → self, a retain cycle.
        transactionRepository.changes
            .map { transactions in "\(transactions.count) transactions" }
            .sink { [weak self] text in
                self?.summary = text
            }
            .store(in: &cancellables)
    }

    func addTapped() {
        onAddTransaction?()
    }
}
