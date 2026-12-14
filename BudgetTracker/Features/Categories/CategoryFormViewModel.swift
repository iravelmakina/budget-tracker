import Combine
import Foundation

/// Create or edit a category: name, icon and colour (owner: Kristina). The monthly limit is set on the budget screen.
@MainActor
final class CategoryFormViewModel {
    enum Mode {
        case add
        case edit(Category)
    }

    struct IconOption: Equatable {
        let symbolName: String
        /// Spoken by VoiceOver, e.g. "Groceries".
        let name: String
    }

    /// A colour to pick. The view model only knows the stored hex values; the view draws them.
    struct ColorOption: Equatable {
        let name: String
        let hex: String
        /// Another stored value that means the same colour (e.g. its dark-mode hex in older data).
        var alternateHexes: [String] = []

        func matches(_ stored: String) -> Bool {
            ([hex] + alternateHexes).contains { $0.caseInsensitiveCompare(stored) == .orderedSame }
        }
    }

    /// Symbols that fit a budgeting app. All exist in SF Symbols on iOS 17.
    nonisolated static let defaultIcons: [IconOption] = [
        IconOption(symbolName: "cart.fill", name: "Groceries"),
        IconOption(symbolName: "fork.knife", name: "Restaurants"),
        IconOption(symbolName: "cup.and.saucer.fill", name: "Cafes"),
        IconOption(symbolName: "bus.fill", name: "Public transport"),
        IconOption(symbolName: "car.fill", name: "Car"),
        IconOption(symbolName: "fuelpump.fill", name: "Fuel"),
        IconOption(symbolName: "airplane", name: "Travel"),
        IconOption(symbolName: "house.fill", name: "Home"),
        IconOption(symbolName: "bolt.fill", name: "Utilities"),
        IconOption(symbolName: "wifi", name: "Internet"),
        IconOption(symbolName: "phone.fill", name: "Phone"),
        IconOption(symbolName: "tshirt.fill", name: "Clothes"),
        IconOption(symbolName: "bag.fill", name: "Shopping"),
        IconOption(symbolName: "gift.fill", name: "Gifts"),
        IconOption(symbolName: "heart.fill", name: "Health"),
        IconOption(symbolName: "pills.fill", name: "Pharmacy"),
        IconOption(symbolName: "figure.run", name: "Sport"),
        IconOption(symbolName: "graduationcap.fill", name: "Education"),
        IconOption(symbolName: "book.fill", name: "Books"),
        IconOption(symbolName: "film.fill", name: "Entertainment"),
        IconOption(symbolName: "gamecontroller.fill", name: "Games"),
        IconOption(symbolName: "music.note", name: "Music"),
        IconOption(symbolName: "pawprint.fill", name: "Pets"),
        IconOption(symbolName: "banknote.fill", name: "Salary"),
        IconOption(symbolName: "creditcard.fill", name: "Card"),
        IconOption(symbolName: "chart.line.uptrend.xyaxis", name: "Investments")
    ]

    nonisolated static let maxNameLength = 40

    let title: String
    let iconOptions: [IconOption]
    let colorOptions: [ColorOption]

    @Published private(set) var name: String
    @Published private(set) var selectedIcon: String
    /// The stored hex of the chosen colour. Kept as it is when editing, until the user picks another colour.
    @Published private(set) var selectedColorHex: String
    /// Why the name can't be saved, e.g. a duplicate. `nil` while it's fine or still empty.
    @Published private(set) var validationMessage: String?
    @Published private(set) var canSave = false
    /// Set when saving fails.
    @Published private(set) var errorMessage: String?

    /// Set by the coordinator: closes the form after Save or Cancel.
    var onFinish: (() -> Void)?

    private let mode: Mode
    private let categoryRepository: CategoryRepository
    private let initialValues: (name: String, icon: String, colorHex: String)
    private var otherNames: [String] = []
    private var cancellables = Set<AnyCancellable>()

    init(
        mode: Mode,
        categoryRepository: CategoryRepository,
        colorOptions: [ColorOption],
        iconOptions: [IconOption] = CategoryFormViewModel.defaultIcons
    ) {
        self.mode = mode
        self.categoryRepository = categoryRepository
        self.colorOptions = colorOptions

        let initial: (name: String, icon: String, colorHex: String)
        switch mode {
        case .add:
            title = "New category"
            initial = ("", iconOptions.first?.symbolName ?? "questionmark", colorOptions.first?.hex ?? "#8E8E93")
            self.iconOptions = iconOptions
        case .edit(let category):
            title = "Edit category"
            initial = (category.name, category.iconName, category.colorHex)
            // A category may use a symbol that isn't offered; keep it pickable so it isn't lost.
            let known = iconOptions.contains { $0.symbolName == category.iconName }
            self.iconOptions = known ? iconOptions : [IconOption(symbolName: category.iconName, name: "Current icon")] + iconOptions
        }
        initialValues = initial
        name = initial.name
        selectedIcon = initial.icon
        selectedColorHex = initial.colorHex

        let editedID: UUID? = { if case .edit(let category) = mode { return category.id } else { return nil } }()
        categoryRepository.changes
            .sink { [weak self] categories in
                self?.otherNames = categories.filter { $0.id != editedID }.map(\.name)
                self?.validate()
            }
            .store(in: &cancellables)
    }

    func setName(_ text: String) {
        name = String(text.prefix(Self.maxNameLength))
        validate()
        updateHasChanges()
    }

    func selectIcon(_ symbolName: String) {
        selectedIcon = symbolName
        updateHasChanges()
    }

    func selectColor(_ option: ColorOption) {
        guard !option.matches(selectedColorHex) else { return }
        selectedColorHex = option.hex
        updateHasChanges()
    }

    func isSelected(_ option: ColorOption) -> Bool {
        option.matches(selectedColorHex)
    }

    /// True once anything differs from how the form opened, so the sheet can't be swiped away by accident.
    @Published private(set) var hasChanges = false

    var selectedIconName: String {
        iconOptions.first { $0.symbolName == selectedIcon }?.name ?? selectedIcon
    }

    func save() {
        validate()
        guard canSave else { return }
        let trimmed = trimmedName
        do {
            switch mode {
            case .add:
                try categoryRepository.add(Category(name: trimmed, iconName: selectedIcon, colorHex: selectedColorHex))
            case .edit(var category):
                category.name = trimmed
                category.iconName = selectedIcon
                category.colorHex = selectedColorHex
                try categoryRepository.update(category)
            }
            onFinish?()
        } catch {
            errorMessage = "Couldn't save the category: \(error.localizedDescription)"
        }
    }

    func cancel() {
        onFinish?()
    }

    func errorShown() {
        errorMessage = nil
    }

    private func updateHasChanges() {
        hasChanges = name != initialValues.name || selectedIcon != initialValues.icon || selectedColorHex != initialValues.colorHex
    }

    private var trimmedName: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func validate() {
        let trimmed = trimmedName
        if trimmed.isEmpty {
            validationMessage = nil
            canSave = false
        } else if otherNames.contains(where: { $0.caseInsensitiveCompare(trimmed) == .orderedSame }) {
            validationMessage = "A category named \"\(trimmed)\" already exists."
            canSave = false
        } else {
            validationMessage = nil
            canSave = true
        }
    }
}
