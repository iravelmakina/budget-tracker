import XCTest
@testable import BudgetTracker

final class AmountParserTests: XCTestCase {
    private let parser = AmountParser()

    func testParse() {
        let cases: [(input: String, expected: Result<Decimal, AmountValidationError>)] = [
            ("12", .success(decimal("12"))),
            ("12,5", .success(decimal("12.5"))),
            ("12.50", .success(decimal("12.5"))),
            ("1 234,56", .success(decimal("1234.56"))),
            ("1\u{00A0}234,56", .success(decimal("1234.56"))),   // no-break space, as number formatters write it
            (" 7 ", .success(decimal("7"))),
            ("007", .success(decimal("7"))),
            ("12,", .success(decimal("12"))),
            (",5", .success(decimal("0.5"))),
            ("0,01", .success(decimal("0.01"))),
            ("999 999 999,99", .success(AmountParser.maximumAmount)),
            ("0", .failure(.notPositive)),
            ("0,00", .failure(.notPositive)),
            ("", .failure(.empty)),
            ("   ", .failure(.empty)),
            (",", .failure(.empty)),
            ("-5", .failure(.negative)),
            ("\u{2212}5", .failure(.negative)),
            ("abc", .failure(.invalidCharacters)),
            ("12a", .failure(.invalidCharacters)),
            ("1e5", .failure(.invalidCharacters)),
            ("\u{0663}", .failure(.invalidCharacters)),          // Arabic-Indic digit three
            ("1,234", .failure(.tooManyFractionDigits)),
            ("999999999.995", .failure(.tooManyFractionDigits)),
            ("1.2.3", .failure(.multipleSeparators)),
            ("1,2.3", .failure(.multipleSeparators)),
            ("1 000 000 000", .failure(.tooLarge)),
            ("1000000000.00", .failure(.tooLarge))               // maximum + 0.01
        ]

        for (input, expected) in cases {
            XCTAssertEqual(parser.parse(input), expected, "input: \"\(input)\"")
        }
    }

    func testMaximumAmountIsExact() {
        XCTAssertEqual(AmountParser.maximumAmount, decimal("999999999.99"))
    }

    func testIsAcceptableInput() {
        let cases: [(input: String, expected: Bool)] = [
            ("", true),
            ("0", true),
            ("1", true),
            ("12,", true),
            (",", true),
            ("12,3", true),
            ("12.34", true),
            ("1 234", true),
            ("123456789", true),
            ("123456789,99", true),
            ("12,345", false),       // third decimal digit
            ("12,3,", false),        // second separator
            ("1.2,", false),
            ("1234567890", false),   // above the maximum
            ("-", false),
            ("a", false)
        ]

        for (input, expected) in cases {
            XCTAssertEqual(parser.isAcceptableInput(input), expected, "input: \"\(input)\"")
        }
    }
}
