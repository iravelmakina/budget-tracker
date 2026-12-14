import Combine
import UIKit

/// The add / edit category sheet: a name with a live preview, an icon grid and a colour grid (owner: Kristina).
final class CategoryFormViewController: UIViewController {
    private enum Section: Int, CaseIterable {
        case name
        case icon
        case color

        var title: String? {
            switch self {
            case .name: return nil
            case .icon: return "Icon"
            case .color: return "Color"
            }
        }
    }

    private let viewModel: CategoryFormViewModel
    private lazy var collectionView = UICollectionView(frame: .zero, collectionViewLayout: makeLayout())
    /// The choice being shown. `@Published` sends before the property changes, so cells read these.
    private lazy var shownIcon = viewModel.selectedIcon
    private lazy var shownColorHex = viewModel.selectedColorHex
    private var cancellables = Set<AnyCancellable>()

    init(viewModel: CategoryFormViewModel) {
        self.viewModel = viewModel
        super.init(nibName: nil, bundle: nil)
        title = viewModel.title
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func loadView() {
        view = collectionView
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        collectionView.backgroundColor = Palette.background
        collectionView.keyboardDismissMode = .interactive
        collectionView.accessibilityIdentifier = "categoryForm.collection"
        collectionView.register(NameFieldCell.self, forCellWithReuseIdentifier: NameFieldCell.reuseIdentifier)
        collectionView.register(IconChoiceCell.self, forCellWithReuseIdentifier: IconChoiceCell.reuseIdentifier)
        collectionView.register(ColorChoiceCell.self, forCellWithReuseIdentifier: ColorChoiceCell.reuseIdentifier)
        collectionView.register(
            UICollectionViewListCell.self,
            forSupplementaryViewOfKind: UICollectionView.elementKindSectionHeader,
            withReuseIdentifier: "header"
        )
        collectionView.dataSource = self
        collectionView.delegate = self

        let cancel = UIBarButtonItem(systemItem: .cancel, primaryAction: UIAction { [weak self] _ in
            self?.viewModel.cancel()
        })
        cancel.accessibilityIdentifier = "categoryForm.cancel"
        let save = UIBarButtonItem(title: "Save", primaryAction: UIAction { [weak self] _ in
            self?.save()
        })
        save.style = .done
        save.accessibilityIdentifier = "categoryForm.save"
        navigationItem.leftBarButtonItem = cancel
        navigationItem.rightBarButtonItem = save

        bind()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        // The sheet's delegate is set once it is presented.
        navigationController?.presentationController?.delegate = self
        if case .some(let cell as NameFieldCell) = collectionView.cellForItem(at: IndexPath(item: 0, section: 0)),
           viewModel.name.isEmpty {
            cell.textField.becomeFirstResponder()
        }
    }

    private func bind() {
        viewModel.$canSave
            .sink { [weak self] canSave in self?.navigationItem.rightBarButtonItem?.isEnabled = canSave }
            .store(in: &cancellables)

        viewModel.$validationMessage
            .dropFirst()
            .sink { [weak self] message in self?.nameCell?.setValidationMessage(message) }
            .store(in: &cancellables)

        // Icon or colour picked: redraw the preview and the two grids, but not the name cell (it would lose focus).
        Publishers.CombineLatest(viewModel.$selectedIcon, viewModel.$selectedColorHex)
            .dropFirst()
            .sink { [weak self] icon, colorHex in
                guard let self else { return }
                self.shownIcon = icon
                self.shownColorHex = colorHex
                self.nameCell?.setPreview(symbolName: icon, colorHex: colorHex)
                let paths = [Section.icon, Section.color].flatMap { section in
                    (0..<self.collectionView.numberOfItems(inSection: section.rawValue)).map {
                        IndexPath(item: $0, section: section.rawValue)
                    }
                }
                self.collectionView.reconfigureItems(at: paths)
            }
            .store(in: &cancellables)

        viewModel.$hasChanges
            .sink { [weak self] hasChanges in self?.isModalInPresentation = hasChanges }
            .store(in: &cancellables)

        viewModel.$errorMessage
            .compactMap { $0 }
            .sink { [weak self] message in self?.showError(message) }
            .store(in: &cancellables)
    }

    private var nameCell: NameFieldCell? {
        collectionView.cellForItem(at: IndexPath(item: 0, section: Section.name.rawValue)) as? NameFieldCell
    }

    private func save() {
        view.endEditing(true)
        viewModel.save()
    }

    private func showError(_ message: String) {
        let alert = UIAlertController(title: "Something went wrong", message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default) { [weak self] _ in
            self?.viewModel.errorShown()
        })
        present(alert, animated: true)
    }

    // MARK: Layout

    private func makeLayout() -> UICollectionViewLayout {
        UICollectionViewCompositionalLayout { sectionIndex, environment in
            guard let section = Section(rawValue: sectionIndex) else { return nil }
            switch section {
            case .name:
                var configuration = UICollectionLayoutListConfiguration(appearance: .insetGrouped)
                configuration.backgroundColor = Palette.background
                return NSCollectionLayoutSection.list(using: configuration, layoutEnvironment: environment)
            case .icon, .color:
                return Self.gridSection(environment: environment)
            }
        }
    }

    /// Square tappable cells, at least 44 pt (HIG), with as many columns as fit; fewer at large text sizes.
    private static func gridSection(environment: NSCollectionLayoutEnvironment) -> NSCollectionLayoutSection {
        let inset = Spacing.medium + Spacing.xSmall
        let width = environment.container.effectiveContentSize.width - inset * 2
        let side = max(44, Typography.scaled(48))
        let columns = max(3, min(8, Int(width / (side + Spacing.small))))

        let item = NSCollectionLayoutItem(layoutSize: NSCollectionLayoutSize(
            widthDimension: .fractionalWidth(1 / CGFloat(columns)),
            heightDimension: .fractionalHeight(1)
        ))
        item.contentInsets = NSDirectionalEdgeInsets(
            top: Spacing.xSmall, leading: Spacing.xSmall, bottom: Spacing.xSmall, trailing: Spacing.xSmall
        )
        let group = NSCollectionLayoutGroup.horizontal(
            layoutSize: NSCollectionLayoutSize(
                widthDimension: .fractionalWidth(1),
                heightDimension: .absolute(width / CGFloat(columns))
            ),
            repeatingSubitem: item,
            count: columns
        )
        let section = NSCollectionLayoutSection(group: group)
        section.contentInsets = NSDirectionalEdgeInsets(top: 0, leading: inset, bottom: Spacing.large, trailing: inset)
        let header = NSCollectionLayoutBoundarySupplementaryItem(
            layoutSize: NSCollectionLayoutSize(widthDimension: .fractionalWidth(1), heightDimension: .estimated(32)),
            elementKind: UICollectionView.elementKindSectionHeader,
            alignment: .top
        )
        section.boundarySupplementaryItems = [header]
        return section
    }
}

extension CategoryFormViewController: UICollectionViewDataSource {
    func numberOfSections(in collectionView: UICollectionView) -> Int {
        Section.allCases.count
    }

    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        switch Section(rawValue: section) {
        case .name: return 1
        case .icon: return viewModel.iconOptions.count
        case .color: return viewModel.colorOptions.count
        case nil: return 0
        }
    }

    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        switch Section(rawValue: indexPath.section) {
        case .name:
            let cell = collectionView.dequeueReusableCell(withReuseIdentifier: NameFieldCell.reuseIdentifier, for: indexPath)
            if let cell = cell as? NameFieldCell {
                cell.textField.text = viewModel.name
                cell.setPreview(symbolName: shownIcon, colorHex: shownColorHex)
                cell.setValidationMessage(viewModel.validationMessage)
                cell.onTextChange = { [weak self] text in self?.viewModel.setName(text) }
                cell.onReturn = { [weak self] in self?.save() }
            }
            return cell
        case .icon:
            let option = viewModel.iconOptions[indexPath.item]
            let cell = collectionView.dequeueReusableCell(withReuseIdentifier: IconChoiceCell.reuseIdentifier, for: indexPath)
            (cell as? IconChoiceCell)?.configure(
                option: option,
                colorHex: shownColorHex,
                isSelected: option.symbolName == shownIcon
            )
            return cell
        case .color, nil:
            let option = viewModel.colorOptions[indexPath.item]
            let cell = collectionView.dequeueReusableCell(withReuseIdentifier: ColorChoiceCell.reuseIdentifier, for: indexPath)
            (cell as? ColorChoiceCell)?.configure(option: option, isSelected: option.matches(shownColorHex))
            return cell
        }
    }

    func collectionView(
        _ collectionView: UICollectionView,
        viewForSupplementaryElementOfKind kind: String,
        at indexPath: IndexPath
    ) -> UICollectionReusableView {
        let header = collectionView.dequeueReusableSupplementaryView(ofKind: kind, withReuseIdentifier: "header", for: indexPath)
        if let header = header as? UICollectionViewListCell {
            var content = UIListContentConfiguration.groupedHeader()
            content.text = Section(rawValue: indexPath.section)?.title
            header.contentConfiguration = content
            header.accessibilityTraits = .header
        }
        return header
    }
}

extension CategoryFormViewController: UICollectionViewDelegate {
    func collectionView(_ collectionView: UICollectionView, shouldSelectItemAt indexPath: IndexPath) -> Bool {
        indexPath.section != Section.name.rawValue
    }

    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        collectionView.deselectItem(at: indexPath, animated: false)
        switch Section(rawValue: indexPath.section) {
        case .icon: viewModel.selectIcon(viewModel.iconOptions[indexPath.item].symbolName)
        case .color: viewModel.selectColor(viewModel.colorOptions[indexPath.item])
        default: break
        }
    }
}

extension CategoryFormViewController: UIAdaptivePresentationControllerDelegate {
    /// Swiping down with unsaved changes asks first instead of silently losing them (HIG, sheets).
    func presentationControllerDidAttemptToDismiss(_ presentationController: UIPresentationController) {
        let sheet = UIAlertController(title: nil, message: nil, preferredStyle: .actionSheet)
        sheet.addAction(UIAlertAction(title: "Discard Changes", style: .destructive) { [weak self] _ in
            self?.viewModel.cancel()
        })
        sheet.addAction(UIAlertAction(title: "Keep Editing", style: .cancel))
        sheet.popoverPresentationController?.barButtonItem = navigationItem.leftBarButtonItem
        present(sheet, animated: true)
    }
}

// MARK: - Cells

/// The name field with a live preview of the icon and colour.
private final class NameFieldCell: UICollectionViewListCell, UITextFieldDelegate {
    static let reuseIdentifier = "NameFieldCell"

    let textField = UITextField()
    var onTextChange: ((String) -> Void)?
    var onReturn: (() -> Void)?

    private let previewView = CategoryIconView(diameter: 44, relativeTo: .title2)
    private let validationLabel = UILabel(style: .footnote, color: Palette.negative)

    override init(frame: CGRect) {
        super.init(frame: frame)
        textField.placeholder = "Name"
        textField.font = Typography.font(.title3, weight: .semibold)
        textField.adjustsFontForContentSizeCategory = true
        textField.clearButtonMode = .whileEditing
        textField.autocapitalizationType = .sentences
        textField.returnKeyType = .done
        textField.accessibilityIdentifier = "categoryForm.name"
        textField.accessibilityLabel = "Category name"
        textField.delegate = self
        textField.addAction(UIAction { [weak self] _ in
            self?.onTextChange?(self?.textField.text ?? "")
        }, for: .editingChanged)

        validationLabel.isHidden = true
        validationLabel.accessibilityIdentifier = "categoryForm.validation"

        let fieldStack = UIStackView(arrangedSubviews: [textField, validationLabel])
        fieldStack.axis = .vertical
        fieldStack.spacing = Spacing.xSmall
        let row = UIStackView(arrangedSubviews: [previewView, fieldStack])
        row.spacing = Spacing.medium
        row.alignment = .center
        row.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(row)
        NSLayoutConstraint.activate([
            row.topAnchor.constraint(equalTo: contentView.layoutMarginsGuide.topAnchor),
            row.leadingAnchor.constraint(equalTo: contentView.layoutMarginsGuide.leadingAnchor),
            row.trailingAnchor.constraint(equalTo: contentView.layoutMarginsGuide.trailingAnchor),
            row.bottomAnchor.constraint(equalTo: contentView.layoutMarginsGuide.bottomAnchor)
        ])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func setPreview(symbolName: String, colorHex: String) {
        previewView.configure(symbolName: symbolName, colorHex: colorHex)
    }

    func setValidationMessage(_ message: String?) {
        validationLabel.text = message
        validationLabel.isHidden = message == nil
        if let message {
            UIAccessibility.post(notification: .announcement, argument: message)
        }
    }

    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        onReturn?()
        return false
    }
}

/// One SF Symbol to choose. The chosen one is filled with the category's colour.
private final class IconChoiceCell: UICollectionViewCell {
    static let reuseIdentifier = "IconChoiceCell"
    private let imageView = UIImageView()

    override init(frame: CGRect) {
        super.init(frame: frame)
        contentView.layer.cornerRadius = CornerRadius.medium
        contentView.layer.cornerCurve = .continuous
        imageView.contentMode = .center
        imageView.preferredSymbolConfiguration = UIImage.SymbolConfiguration(textStyle: .title3)
        imageView.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(imageView)
        NSLayoutConstraint.activate([
            imageView.centerXAnchor.constraint(equalTo: contentView.centerXAnchor),
            imageView.centerYAnchor.constraint(equalTo: contentView.centerYAnchor)
        ])
        isAccessibilityElement = true
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(option: CategoryFormViewModel.IconOption, colorHex: String, isSelected: Bool) {
        imageView.image = UIImage(systemName: option.symbolName) ?? UIImage(systemName: "questionmark")
        contentView.backgroundColor = isSelected ? Palette.color(forCategoryHex: colorHex) : Palette.surface
        imageView.tintColor = isSelected ? Palette.onColor : Palette.primaryText
        accessibilityLabel = option.name
        accessibilityTraits = isSelected ? [.button, .selected] : .button
        accessibilityIdentifier = "icon.\(option.symbolName)"
    }
}

/// One colour to choose: a circle, with a checkmark when chosen (so the choice isn't shown by colour alone).
private final class ColorChoiceCell: UICollectionViewCell {
    static let reuseIdentifier = "ColorChoiceCell"
    private let swatch = UIView()
    private let checkmark = UIImageView(image: UIImage(systemName: "checkmark"))

    override init(frame: CGRect) {
        super.init(frame: frame)
        swatch.translatesAutoresizingMaskIntoConstraints = false
        swatch.layer.cornerCurve = .circular
        checkmark.tintColor = Palette.onColor
        checkmark.preferredSymbolConfiguration = UIImage.SymbolConfiguration(textStyle: .headline, scale: .medium)
        checkmark.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(swatch)
        swatch.addSubview(checkmark)
        NSLayoutConstraint.activate([
            swatch.centerXAnchor.constraint(equalTo: contentView.centerXAnchor),
            swatch.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            swatch.widthAnchor.constraint(equalTo: contentView.widthAnchor, multiplier: 0.8),
            swatch.heightAnchor.constraint(equalTo: swatch.widthAnchor),
            checkmark.centerXAnchor.constraint(equalTo: swatch.centerXAnchor),
            checkmark.centerYAnchor.constraint(equalTo: swatch.centerYAnchor)
        ])
        isAccessibilityElement = true
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        swatch.layer.cornerRadius = swatch.bounds.width / 2
    }

    func configure(option: CategoryFormViewModel.ColorOption, isSelected: Bool) {
        swatch.backgroundColor = Palette.color(forCategoryHex: option.hex)
        checkmark.isHidden = !isSelected
        accessibilityLabel = option.name
        accessibilityTraits = isSelected ? [.button, .selected] : .button
        accessibilityIdentifier = "color.\(option.name)"
    }
}
