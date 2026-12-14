import Combine
import UIKit

final class TransactionFormViewController: UIViewController {
    private enum Section {
        case type
        case amount
        case category
        case date
        case note
        case delete
    }

    private let viewModel: TransactionFormViewModel
    private let sections: [Section]
    private let tableView = UITableView(frame: .zero, style: .insetGrouped)
    private let typeCell = SegmentedControlCell(items: [
        String(localized: "Expense", comment: "Transaction type"),
        String(localized: "Income", comment: "Transaction type")
    ])
    private let amountCell = AmountInputCell()
    private let dateCell = DatePickerCell(title: String(localized: "Date", comment: "Transaction form row"))
    private let noteCell = TextFieldCell(
        placeholder: String(localized: "Note (optional)", comment: "Transaction form note placeholder"),
        accessibilityIdentifier: "transactionForm.note"
    )
    private let amountFooter = ValidationFooterView()
    private lazy var cancelButton = UIBarButtonItem(systemItem: .cancel, primaryAction: UIAction { [weak self] _ in
        self?.cancelTapped()
    })
    private lazy var saveButton = UIBarButtonItem(systemItem: .save, primaryAction: UIAction { [weak self] _ in
        self?.view.endEditing(true)
        self?.viewModel.save()
    })
    private var hasFocusedAmount = false
    private var displayedCategory: Category?
    private var displayedCategories: [Category] = []
    private var cancellables = Set<AnyCancellable>()

    init(viewModel: TransactionFormViewModel) {
        self.viewModel = viewModel
        sections = viewModel.isEditing
            ? [.type, .amount, .category, .date, .note, .delete]
            : [.type, .amount, .category, .date, .note]
        super.init(nibName: nil, bundle: nil)
        title = viewModel.title
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    deinit {
        #if DEBUG
        print("deinit \(Self.self)")
        #endif
    }

    override func loadView() {
        view = tableView
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        cancelButton.accessibilityIdentifier = "transactionForm.cancel"
        saveButton.accessibilityIdentifier = "transactionForm.save"
        navigationItem.leftBarButtonItem = cancelButton
        navigationItem.rightBarButtonItem = saveButton
        navigationItem.largeTitleDisplayMode = .never

        tableView.dataSource = self
        tableView.delegate = self
        tableView.keyboardDismissMode = .interactive
        tableView.accessibilityIdentifier = "transactionForm.table"
        tableView.sectionFooterHeight = UITableView.automaticDimension
        tableView.estimatedSectionFooterHeight = 20
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: "cell")

        configureFields()
        bind()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        guard !hasFocusedAmount else { return }
        hasFocusedAmount = true
        if !viewModel.isEditing {
            amountCell.textField.becomeFirstResponder()
        }
    }

    private func configureFields() {
        typeCell.segmentedControl.selectedSegmentIndex = viewModel.type == .expense ? 0 : 1
        typeCell.segmentedControl.accessibilityIdentifier = "transactionForm.type"
        typeCell.segmentedControl.addAction(UIAction { [weak self] action in
            guard let control = action.sender as? UISegmentedControl else { return }
            self?.viewModel.typeChanged(control.selectedSegmentIndex == 0 ? .expense : .income)
        }, for: .valueChanged)

        amountCell.textField.text = viewModel.amountText
        amountCell.currencyLabel.text = viewModel.currencySymbol
        amountCell.currencyLabel.accessibilityLabel = viewModel.currencyCode
        amountCell.textField.delegate = self
        amountCell.textField.inputAccessoryView = makeKeyboardToolbar()
        amountCell.textField.addAction(UIAction { [weak self] action in
            guard let field = action.sender as? UITextField else { return }
            self?.viewModel.amountChanged(field.text ?? "")
        }, for: .editingChanged)

        dateCell.datePicker.maximumDate = viewModel.maximumDate
        dateCell.datePicker.date = viewModel.date
        dateCell.datePicker.addAction(UIAction { [weak self] action in
            guard let self, let picker = action.sender as? UIDatePicker else { return }
            self.viewModel.dateChanged(picker.date)
            picker.date = self.viewModel.date
        }, for: .valueChanged)

        noteCell.textField.text = viewModel.note
        noteCell.textField.delegate = self
        noteCell.textField.addAction(UIAction { [weak self] action in
            guard let field = action.sender as? UITextField else { return }
            self?.viewModel.noteChanged(field.text ?? "")
        }, for: .editingChanged)
    }

    private func bind() {
        viewModel.$isSaveEnabled
            .sink { [weak self] isEnabled in
                self?.saveButton.isEnabled = isEnabled
            }
            .store(in: &cancellables)

        viewModel.$isSaving
            .sink { [weak self] isSaving in
                self?.cancelButton.isEnabled = !isSaving
            }
            .store(in: &cancellables)

        viewModel.$hasUnsavedChanges
            .sink { [weak self] hasChanges in
                self?.isModalInPresentation = hasChanges
                self?.navigationController?.isModalInPresentation = hasChanges
            }
            .store(in: &cancellables)

        viewModel.$amountError
            .removeDuplicates()
            .sink { [weak self] message in
                self?.showAmountError(message)
            }
            .store(in: &cancellables)

        Publishers.CombineLatest(viewModel.$category, viewModel.$categories)
            .sink { [weak self] category, categories in
                self?.displayedCategory = category
                self?.displayedCategories = categories
                self?.reloadCategoryRow()
            }
            .store(in: &cancellables)

        viewModel.$errorMessage
            .compactMap { $0 }
            .sink { [weak self] message in
                self?.showError(message)
            }
            .store(in: &cancellables)
    }

    private func showAmountError(_ message: String?) {
        guard amountFooter.message != message else { return }
        amountFooter.message = message
        if isViewLoaded, view.window != nil {
            tableView.performBatchUpdates(nil)
        }
        if let message {
            UIAccessibility.post(notification: .announcement, argument: message)
        }
    }

    private func reloadCategoryRow() {
        guard isViewLoaded, let index = sections.firstIndex(of: .category) else { return }
        tableView.reloadSections(IndexSet(integer: index), with: .none)
    }

    private func makeKeyboardToolbar() -> UIToolbar {
        let toolbar = UIToolbar(frame: CGRect(x: 0, y: 0, width: 320, height: 44))
        let done = UIBarButtonItem(systemItem: .done, primaryAction: UIAction { [weak self] _ in
            self?.view.endEditing(true)
        })
        done.accessibilityIdentifier = "transactionForm.keyboardDone"
        toolbar.items = [UIBarButtonItem(systemItem: .flexibleSpace), done]
        toolbar.sizeToFit()
        return toolbar
    }

    private func cancelTapped() {
        if viewModel.hasUnsavedChanges {
            confirmDiscard()
        } else {
            viewModel.cancel()
        }
    }

    private func confirmDiscard() {
        guard presentedViewController == nil else { return }
        let sheet = UIAlertController(
            title: String(localized: "Discard changes?", comment: "Unsaved changes sheet"),
            message: nil,
            preferredStyle: .actionSheet
        )
        sheet.addAction(UIAlertAction(title: String(localized: "Discard Changes", comment: "Unsaved changes sheet"), style: .destructive) { [weak self] _ in
            self?.viewModel.cancel()
        })
        sheet.addAction(UIAlertAction(title: String(localized: "Keep Editing", comment: "Unsaved changes sheet"), style: .cancel))
        sheet.popoverPresentationController?.barButtonItem = cancelButton
        present(sheet, animated: true)
    }

    private func confirmDelete(from sourceView: UIView?) {
        let sheet = UIAlertController(
            title: nil,
            message: String(localized: "This transaction will be deleted.", comment: "Delete confirmation"),
            preferredStyle: .actionSheet
        )
        sheet.addAction(UIAlertAction(title: String(localized: "Delete Transaction", comment: "Delete confirmation"), style: .destructive) { [weak self] _ in
            self?.viewModel.delete()
        })
        sheet.addAction(UIAlertAction(title: String(localized: "Cancel", comment: "Delete confirmation"), style: .cancel))
        if let sourceView {
            sheet.popoverPresentationController?.sourceView = sourceView
            sheet.popoverPresentationController?.sourceRect = sourceView.bounds
        }
        present(sheet, animated: true)
    }

    private func showError(_ message: String) {
        guard presentedViewController == nil else { return }
        let alert = UIAlertController(
            title: String(localized: "Couldn't save", comment: "Error alert title"),
            message: message,
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: String(localized: "OK", comment: "Alert button"), style: .default) { [weak self] _ in
            self?.viewModel.didDismissError()
        })
        present(alert, animated: true)
    }

    private func categoryCell(for indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "cell", for: indexPath)
        if displayedCategories.isEmpty {
            var content = UIListContentConfiguration.subtitleCell()
            content.text = String(localized: "No categories yet", comment: "Transaction form hint")
            content.secondaryText = String(localized: "Add one in the Categories tab first.", comment: "Transaction form hint")
            content.secondaryTextProperties.color = .secondaryLabel
            cell.contentConfiguration = content
            cell.accessoryType = .none
            cell.selectionStyle = .none
            cell.accessibilityIdentifier = "transactionForm.noCategories"
            cell.accessibilityTraits = .staticText
        } else {
            var content = UIListContentConfiguration.valueCell()
            content.text = String(localized: "Category", comment: "Transaction form row")
            if let category = displayedCategory {
                content.secondaryText = category.name
                content.image = UIImage(systemName: category.iconName)
                content.imageProperties.tintColor = UIColor(hex: category.colorHex) ?? .systemGray
            } else {
                content.secondaryText = String(localized: "Choose", comment: "No category selected")
                content.image = nil
            }
            cell.contentConfiguration = content
            cell.accessoryType = .disclosureIndicator
            cell.selectionStyle = .default
            cell.accessibilityIdentifier = "transactionForm.category"
            cell.accessibilityTraits = .button
        }
        return cell
    }

    private func deleteCell(for indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "cell", for: indexPath)
        var content = UIListContentConfiguration.cell()
        content.text = String(localized: "Delete Transaction", comment: "Transaction form row")
        content.textProperties.color = .systemRed
        content.textProperties.alignment = .center
        cell.contentConfiguration = content
        cell.accessoryType = .none
        cell.selectionStyle = .default
        cell.accessibilityIdentifier = "transactionForm.delete"
        cell.accessibilityTraits = .button
        return cell
    }
}

extension TransactionFormViewController: UITableViewDataSource {
    func numberOfSections(in tableView: UITableView) -> Int {
        sections.count
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        1
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        switch sections[indexPath.section] {
        case .type: return typeCell
        case .amount: return amountCell
        case .category: return categoryCell(for: indexPath)
        case .date: return dateCell
        case .note: return noteCell
        case .delete: return deleteCell(for: indexPath)
        }
    }
}

extension TransactionFormViewController: UITableViewDelegate {
    func tableView(_ tableView: UITableView, viewForFooterInSection section: Int) -> UIView? {
        sections[section] == .amount ? amountFooter : nil
    }

    func tableView(_ tableView: UITableView, shouldHighlightRowAt indexPath: IndexPath) -> Bool {
        switch sections[indexPath.section] {
        case .category: return !displayedCategories.isEmpty
        case .delete: return true
        default: return false
        }
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        switch sections[indexPath.section] {
        case .category where !displayedCategories.isEmpty:
            view.endEditing(true)
            viewModel.didTapCategory()
        case .delete:
            view.endEditing(true)
            confirmDelete(from: tableView.cellForRow(at: indexPath))
        default:
            break
        }
    }
}

extension TransactionFormViewController: UITextFieldDelegate {
    func textField(_ textField: UITextField, shouldChangeCharactersIn range: NSRange, replacementString string: String) -> Bool {
        let current = textField.text ?? ""
        guard let textRange = Range(range, in: current) else { return false }
        let updated = current.replacingCharacters(in: textRange, with: string)
        if textField === amountCell.textField {
            return viewModel.canChangeAmount(to: updated)
        }
        if textField === noteCell.textField {
            return viewModel.canChangeNote(to: updated)
        }
        return true
    }

    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        textField.resignFirstResponder()
        return true
    }
}

extension TransactionFormViewController: UIAdaptivePresentationControllerDelegate {
    func presentationControllerDidAttemptToDismiss(_ presentationController: UIPresentationController) {
        confirmDiscard()
    }
}
