import UIKit

@MainActor
protocol Haptics {
    func success()
}

struct SystemHaptics: Haptics {
    func success() {
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }
}
