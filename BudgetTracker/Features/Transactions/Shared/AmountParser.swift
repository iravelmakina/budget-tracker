import Foundation

/// Why a typed amount can't be saved.
enum AmountValidationError: Error, Equatable {
    /// Nothing typed (or only a separator).
    case empty
    /// Letters or other symbols.
    case invalidCharacters
    /// A minus sign: the sign comes from the transaction type, never from the amount.
    case negative
    /// More than one "," or ".".
    case multipleSeparators
    /// More than two digits after the separator.
    case tooManyFractionDigits
    /// Zero.
    case notPositive
    /// Above `AmountParser.maximumAmount`.
    case tooLarge
}

/// Turns the text of the amount field into a positive `Decimal`, the way `Transaction.amount` stores it.
///
/// Accepts "," and "." as the decimal separator and ignores spaces, so "1 234,56" is 1234.56.
/// The same rules, relaxed for text that is still being typed, back `isAcceptableInput(_:)`,
/// which the form's text field uses to block a third decimal digit or a second separator.
/// Pure and stateless: safe to call from any thread.
struct AmountParser {
    static let maximumFractionDigits = 2
    static let maximumIntegerDigits = 9
    /// 999 999 999.99
    static let maximumAmount = Decimal(sign: .plus, exponent: -2, significand: 99_999_999_999)

    func parse(_ text: String) -> Result<Decimal, AmountValidationError> {
        let parts: Parts
        switch split(text) {
        case .success(let value): parts = value
        case .failure(let error): return .failure(error)
        }
        guard !parts.integer.isEmpty || !parts.fraction.isEmpty else { return .failure(.empty) }
        guard parts.fraction.count <= Self.maximumFractionDigits else { return .failure(.tooManyFractionDigits) }
        guard parts.significantIntegerDigits <= Self.maximumIntegerDigits else { return .failure(.tooLarge) }

        let integer = parts.integer.isEmpty ? "0" : parts.integer
        let normalized = parts.fraction.isEmpty ? integer : "\(integer).\(parts.fraction)"
        // A fixed POSIX locale: the separator has already been normalised to ".".
        guard let value = Decimal(string: normalized, locale: Locale(identifier: "en_US_POSIX")) else {
            return .failure(.invalidCharacters)
        }
        guard value > 0 else { return .failure(.notPositive) }
        guard value <= Self.maximumAmount else { return .failure(.tooLarge) }
        return .success(value)
    }

    /// Whether `text` (the field's whole text after a keystroke) may stay in the field while the user types.
    /// Allows unfinished input such as "", "0" or "12,", but never something no further typing could fix.
    func isAcceptableInput(_ text: String) -> Bool {
        switch split(text) {
        case .success(let parts):
            return parts.fraction.count <= Self.maximumFractionDigits
                && parts.significantIntegerDigits <= Self.maximumIntegerDigits
        case .failure(let error):
            return error == .empty
        }
    }

    // MARK: - Private

    private struct Parts {
        let integer: String
        let fraction: String

        /// Integer digits without leading zeros, so "007" counts as one digit.
        var significantIntegerDigits: Int {
            integer.drop(while: { $0 == "0" }).count
        }
    }

    /// Removes spaces, then checks the characters and splits at the single separator.
    private func split(_ text: String) -> Result<Parts, AmountValidationError> {
        // `isWhitespace` also covers the no-break spaces number formatters put between thousands.
        let compact = text.filter { !$0.isWhitespace }
        guard !compact.isEmpty else { return .failure(.empty) }
        guard !compact.contains(where: { $0 == "-" || $0 == "\u{2212}" }) else { return .failure(.negative) }
        guard compact.allSatisfy({ Self.isDigit($0) || Self.isSeparator($0) }) else {
            return .failure(.invalidCharacters)
        }

        let pieces = compact.split(omittingEmptySubsequences: false, whereSeparator: Self.isSeparator)
        switch pieces.count {
        case 1:
            return .success(Parts(integer: String(pieces[0]), fraction: ""))
        case 2:
            return .success(Parts(integer: String(pieces[0]), fraction: String(pieces[1])))
        default:
            return .failure(.multipleSeparators)
        }
    }

    /// ASCII digits only: `Character.isNumber` would also accept "½" or Arabic-Indic digits.
    private static func isDigit(_ character: Character) -> Bool {
        character.isASCII && character.isNumber
    }

    private static func isSeparator(_ character: Character) -> Bool {
        character == "," || character == "."
    }
}
