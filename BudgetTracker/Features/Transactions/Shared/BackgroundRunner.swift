import Foundation

struct BackgroundRunner {
    private let queue: DispatchQueue

    init(queue: DispatchQueue = DispatchQueue(label: "ua.kse.BudgetTracker.transactions.work", qos: .userInitiated)) {
        self.queue = queue
    }

    func run<Value>(_ work: @escaping () throws -> Value, completion: @escaping (Result<Value, Error>) -> Void) {
        queue.async {
            let result = Result { try work() }
            DispatchQueue.main.async {
                completion(result)
            }
        }
    }
}
