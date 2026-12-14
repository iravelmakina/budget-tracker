import Foundation

/// A spending (or income) category with an optional monthly budget.
struct Category: Identifiable, Equatable, Hashable, Codable {
    let id: UUID
    var name: String
    /// SF Symbol name, e.g. "cart.fill". Shown with `UIImage(systemName:)`.
    var iconName: String
    /// "#RRGGBB". Turn it into a colour with `UIColor(hex:)` from DesignSystem.
    var colorHex: String
    /// `nil` means "no budget for this category".
    var monthlyLimit: Decimal?

    init(
        id: UUID = UUID(),
        name: String,
        iconName: String,
        colorHex: String,
        monthlyLimit: Decimal? = nil
    ) {
        self.id = id
        self.name = name
        self.iconName = iconName
        self.colorHex = colorHex
        self.monthlyLimit = monthlyLimit
    }
}
