import Foundation

enum AmountValidationError: Error, Equatable {
    case empty
    case invalidCharacters
    case negative
    case multipleSeparators
    case tooManyFractionDigits
    case notPositive
    case tooLarge
}

struct AmountParser {
    static let maximumFractionDigits = 2
    static let maximumIntegerDigits = 9
    static let maximumAmount = Decimal(sign: .plus, exponent: -2, significand: 99_999_999_999)

    static func editingText(for amount: Decimal, locale: Locale) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.locale = locale
        formatter.usesGroupingSeparator = false
        formatter.minimumFractionDigits = 0
        formatter.maximumFractionDigits = maximumFractionDigits
        return formatter.string(from: amount as NSDecimalNumber) ?? "\(amount)"
    }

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
        guard let value = Decimal(string: normalized, locale: Locale(identifier: "en_US_POSIX")) else {
            return .failure(.invalidCharacters)
        }
        guard value > 0 else { return .failure(.notPositive) }
        guard value <= Self.maximumAmount else { return .failure(.tooLarge) }
        return .success(value)
    }

    func isAcceptableInput(_ text: String) -> Bool {
        switch split(text) {
        case .success(let parts):
            return parts.fraction.count <= Self.maximumFractionDigits
                && parts.significantIntegerDigits <= Self.maximumIntegerDigits
        case .failure(let error):
            return error == .empty
        }
    }

    private struct Parts {
        let integer: String
        let fraction: String

        var significantIntegerDigits: Int {
            integer.drop(while: { $0 == "0" }).count
        }
    }

    private func split(_ text: String) -> Result<Parts, AmountValidationError> {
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

    private static func isDigit(_ character: Character) -> Bool {
        character.isASCII && character.isNumber
    }

    private static func isSeparator(_ character: Character) -> Bool {
        character == "," || character == "."
    }
}
