import Foundation

struct BackgroundRunner {
    private let queue = DispatchQueue(label: "ua.kse.BudgetTracker.transactions.work", qos: .userInitiated)

    func run<Value>(_ work: @escaping () throws -> Value, completion: @escaping (Result<Value, Error>) -> Void) {
        queue.async {
            let result = Result { try work() }
            DispatchQueue.main.async {
                completion(result)
            }
        }
    }
}
