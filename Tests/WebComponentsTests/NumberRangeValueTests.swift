import HTMLBuilder
import XCTest
@testable import WebComponents

/// A number range as one URL value carries it (`1000..5000`), both ends
/// included, either open, each a decimal as typed.
final class NumberRangeValueTests: XCTestCase {
  func testRangesAndOpenEnds() throws {
    let both = try XCTUnwrap(NumberRangeValue.parse("1000..5000"))
    XCTAssertEqual(both.start, "1000")
    XCTAssertEqual(both.end, "5000")
    XCTAssertEqual(both.param, "1000..5000")
    let until = try XCTUnwrap(NumberRangeValue.parse("..5000"))
    XCTAssertNil(until.start)
    XCTAssertEqual(until.param, "..5000")
    let since = try XCTUnwrap(NumberRangeValue.parse(" 0.05.. "))
    XCTAssertEqual(since.start, "0.05")
    XCTAssertNil(since.end)
    XCTAssertEqual(NumberRangeValue.parse("5..5")?.param, "5..5", "one value is a range of itself")
    XCTAssertEqual(NumberRangeValue.parse("-3.5..-1")?.param, "-3.5..-1")
  }

  func testRejected() {
    for value in ["", "..", "5", "a..b", "1e3..", "1,000..", "1.2.3..", "5..1", "--1..", "1-..", ".."] {
      XCTAssertNil(NumberRangeValue.parse(value), value)
    }
  }

  func testExactDecimalComparisonRejectsInvertedRangesAboveDoublePrecision() {
    XCTAssertNil(NumberRangeValue.parse("9007199254740993..9007199254740992"))
    XCTAssertEqual(
      NumberRangeValue.validate(start: "9007199254740993", end: "9007199254740992"),
      .inverted
    )
    XCTAssertEqual(
      NumberRangeValue.parse("9007199254740992..9007199254740993")?.param,
      "9007199254740992..9007199254740993"
    )
    XCTAssertEqual(
      NumberRangeValue.parse("9007199254740993..9007199254740993")?.param,
      "9007199254740993..9007199254740993"
    )
    XCTAssertNil(NumberRangeValue.parse("-9007199254740992..-9007199254740993"))
    XCTAssertEqual(
      NumberRangeValue.parse("-9007199254740993..-9007199254740992")?.param,
      "-9007199254740993..-9007199254740992"
    )
    XCTAssertNil(NumberRangeValue.parse("0.000000000000000002..0.000000000000000001"))
    XCTAssertEqual(NumberRangeValue.parse("-0..0")?.param, "-0..0")
    XCTAssertEqual(NumberRangeValue.parse("0..-0")?.param, "0..-0")
    XCTAssertNil(NumberRangeValue.from(start: "1.", end: ".5"))
  }

  func testDecimals() {
    XCTAssertEqual(NumberRangeValue.number("0.0123"), 0.0123)
    XCTAssertEqual(NumberRangeValue.number(".5"), 0.5)
    XCTAssertEqual(NumberRangeValue.number("12."), 12)
    XCTAssertEqual(NumberRangeValue.number("-2.25"), -2.25)
    XCTAssertNil(NumberRangeValue.number("."))
    XCTAssertNil(NumberRangeValue.number("-"))
  }

  func testUnambiguousDecimalSeparatorAndCanonicalEndpointLimit() {
    for value in ["0...5", "...5", "-1...0", "1....2", "0..1..2"] {
      XCTAssertNil(NumberRangeValue.parse(value), value)
    }
    XCTAssertEqual(NumberRangeValue.parse("0.. .5")?.param, "0..0.5")
    XCTAssertEqual(NumberRangeValue.from(start: "0.", end: ".5")?.param, "0..0.5")
    let digits = String(repeating: "1", count: 30)
    XCTAssertEqual(NumberRangeValue.parse(".\(digits)..")?.param, "0.\(digits)..")
    XCTAssertNil(NumberRangeValue.parse(".\(digits)1.."))
    XCTAssertNil(NumberRangeValue.from(start: "-.\(digits)", end: ""))
  }

  /// Two typed ends make the value the hidden input submits; none, nothing.
  func testTypedEnds() {
    XCTAssertEqual(NumberRangeInputView.param(start: "100", end: ""), "100..")
    XCTAssertEqual(NumberRangeInputView.param(start: "", end: " 0.5 "), "..0.5")
    XCTAssertEqual(NumberRangeInputView.param(start: "", end: ""), "")
  }

  /// Trailing decimal points are stripped (and leading points gain a leading
  /// zero) before joining `start..end`, so `"0."` + `"2"` serializes as
  /// `"0..2"` instead of `"0...2"` (which would misparse as `0..0.2`).
  func testTrailingAndLeadingDecimalPointsCanonicalizeBeforeSerializing() throws {
    let fromTrailing = try XCTUnwrap(NumberRangeValue.from(start: "0.", end: "2"))
    XCTAssertEqual(fromTrailing.start, "0")
    XCTAssertEqual(fromTrailing.end, "2")
    XCTAssertEqual(fromTrailing.param, "0..2")
    let roundTripped = try XCTUnwrap(NumberRangeValue.parse(fromTrailing.param))
    XCTAssertEqual(roundTripped.start, "0")
    XCTAssertEqual(roundTripped.end, "2")
    XCTAssertEqual(NumberRangeInputView.param(start: "0.", end: "2"), "0..2")

    let openEnd = try XCTUnwrap(NumberRangeValue.from(start: "0.", end: ""))
    XCTAssertEqual(openEnd.param, "0..")
    XCTAssertEqual(NumberRangeValue.parse(openEnd.param)?.param, "0..")

    let openStart = try XCTUnwrap(NumberRangeValue.from(start: "", end: "2."))
    XCTAssertEqual(openStart.param, "..2")

    let negatives = try XCTUnwrap(NumberRangeValue.from(start: "-12.", end: "-3."))
    XCTAssertEqual(negatives.param, "-12..-3")

    let leadingDot = try XCTUnwrap(NumberRangeValue.from(start: "0.", end: ".5"))
    XCTAssertEqual(leadingDot.param, "0..0.5")
    XCTAssertEqual(NumberRangeValue.from(start: "-.5", end: ".5")?.param, "-0.5..0.5")
    XCTAssertEqual(NumberRangeValue.parse(".5..12.")?.param, "0.5..12")
  }

  func testInputDrawsStartAndEnd() {
    let html = NumberRangeInputView(id: "tokens", name: "tokens", value: "1000..", label: "Tokens").render()
    // The ends named for what the range is of, placeholder as label.
    XCTAssertTrue(html.contains("placeholder=\"Tokens start\""))
    XCTAssertTrue(html.contains("placeholder=\"Tokens end\""))
    XCTAssertTrue(html.contains("<span class=\"text-input-label\">Tokens start</span>"))
    XCTAssertTrue(html.contains("<span class=\"text-input-label\">Tokens end</span>"))
    XCTAssertTrue(html.contains("value=\"From 1000\""))
    XCTAssertTrue(html.contains("value=\"1000..\""))
    XCTAssertTrue(html.contains("value=\"1000\""))
    XCTAssertTrue(html.contains("step=\"any\""))
  }

  func testInvalidInputErrorRuleEmitsSelectorListNotDescendantChain() throws {
    let css = HTMLGlobalStyle.collecting {
      _ = NumberRangeInputView(id: "tokens", name: "tokens", label: "Tokens").build()
    }.currentStyleSheets().map(\.css).joined(separator: "\n")

    let expectedField = ".number-range-input-view .number-range-input-field .text-input-input[aria-invalid='true']"
    let expectedStart = ".number-range-input-view .number-range-input-start .text-input-input[aria-invalid='true']"
    let expectedEnd = ".number-range-input-view .number-range-input-end .text-input-input[aria-invalid='true']"
    XCTAssertTrue(css.contains(expectedField), css)
    XCTAssertTrue(css.contains(expectedStart), css)
    XCTAssertTrue(css.contains(expectedEnd), css)
    XCTAssertFalse(
      css.contains(".number-range-input-field .text-input-input[aria-invalid='true'] .number-range-input-start"),
      "Invalid error selector must be a comma-separated list, not a chained descendant selector: \(css)"
    )
  }
}
