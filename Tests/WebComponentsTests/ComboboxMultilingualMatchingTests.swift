import DOMBuilder
import EmbeddedSwiftUtilities
import Foundation
import HTMLBuilder
import XCTest
@testable import WebComponents

/// Verifies Unicode NFC + case-folded search keys on `ComboboxView` options,
/// multilingual matching and underlying-ID resolution (`CafÉ` / `café` / NFD
/// `Cafe\u{0301}`, Cyrillic `Москва`, Greek `Ελλάδα`), preservation of original
/// display labels and underlying values, and WASI-safe client bridge wiring.
final class ComboboxMultilingualMatchingTests: XCTestCase {
  private func attribute(_ name: String, in element: DOM.Element) -> String? {
    element.attributes.first { $0.0 == name }?.1
  }

  private func descendants(of node: DOM.Node) -> [DOM.Element] {
    var found: [DOM.Element] = []
    if let element = node as? DOM.Element {
      found.append(element)
      for child in element.children {
        found.append(contentsOf: descendants(of: child))
      }
    } else if let fragment = node as? DOM.DocumentFragment {
      for child in fragment.children {
        found.append(contentsOf: descendants(of: child))
      }
    }
    return found
  }

  private func renderElement(_ build: () -> DOM.Node) throws -> DOM.Element {
    var node: DOM.Node?
    _ = HTMLGlobalStyle.collecting { node = build() }
    return try XCTUnwrap(node as? DOM.Element)
  }

  private func textContent(of node: DOM.Node) -> String {
    if let text = node as? DOM.Text { return text.data }
    if let element = node as? DOM.Element {
      return element.children.map(textContent(of:)).joined()
    }
    if let fragment = node as? DOM.DocumentFragment {
      return fragment.children.map(textContent(of:)).joined()
    }
    return ""
  }

  func testSSROptionEmitsUnicodeFoldedSearchKeysAndPreservesDisplayAndValue() throws {
    let nfdCafe = "Cafe\u{0301}"
    let options: [ComboboxView.Option] = [
      .init(value: "42", context: "Français", display: "CafÉ", altDisplay: "Über-Café"),
      .init(value: "ru-msk", display: "Москва"),
      .init(value: "el-gr", display: "Ελλάδα"),
      .init(value: "nfd-1", display: nfdCafe),
      .init(value: "seg-1", contextSegments: ["Français", "Littérature"], display: "Poésie"),
    ]

    let root = try renderElement {
      ComboboxView(
        id: "genre",
        name: "genre",
        label: "Genre",
        options: options,
        selectedValue: "42"
      ).build()
    }

    let elements = descendants(of: root)
    let hidden = try XCTUnwrap(elements.first { attribute("data-combobox-value", in: $0) == "true" })
    let visible = try XCTUnwrap(elements.first { attribute("data-combobox-input", in: $0) == "true" })
    XCTAssertEqual(attribute("value", in: hidden), "42")
    XCTAssertEqual(attribute("value", in: visible), "CafÉ")

    let optionElements = elements.filter { attribute("data-combobox-option", in: $0) == "true" }
    XCTAssertEqual(optionElements.count, 5)

    // Option 0: Latin diacritics + context + altDisplay.
    let cafeEl = optionElements[0]
    XCTAssertEqual(attribute("data-value", in: cafeEl), "42")
    XCTAssertEqual(attribute("data-display", in: cafeEl), "CafÉ")
    XCTAssertEqual(Array((attribute("data-display-fold", in: cafeEl) ?? "").utf8), Array("café".utf8))
    XCTAssertEqual(attribute("data-alt-display", in: cafeEl), "Über-Café")
    XCTAssertEqual(Array((attribute("data-alt-display-fold", in: cafeEl) ?? "").utf8), Array("über-café".utf8))
    XCTAssertEqual(attribute("data-context", in: cafeEl), "Français")
    XCTAssertEqual(Array((attribute("data-context-fold", in: cafeEl) ?? "").utf8), Array("français".utf8))
    let cafeDisplaySpan = try XCTUnwrap(
      descendants(of: cafeEl).first { attribute("class", in: $0) == "combobox-option-display-text" }
    )
    XCTAssertTrue(textContent(of: cafeDisplaySpan).contains("CafÉ"))

    // Option 1: Cyrillic (optional fold attrs omitted when absent).
    let moscowEl = optionElements[1]
    XCTAssertEqual(attribute("data-value", in: moscowEl), "ru-msk")
    XCTAssertEqual(attribute("data-display", in: moscowEl), "Москва")
    XCTAssertEqual(Array((attribute("data-display-fold", in: moscowEl) ?? "").utf8), Array("москва".utf8))
    XCTAssertNil(attribute("data-alt-display-fold", in: moscowEl))
    XCTAssertNil(attribute("data-context-fold", in: moscowEl))

    // Option 2: Greek.
    let greeceEl = optionElements[2]
    XCTAssertEqual(attribute("data-value", in: greeceEl), "el-gr")
    XCTAssertEqual(attribute("data-display", in: greeceEl), "Ελλάδα")
    XCTAssertEqual(Array((attribute("data-display-fold", in: greeceEl) ?? "").utf8), Array("ελλάδα".utf8))

    // Option 3: NFD display preserves raw display bytes while folding to NFC lowercase.
    let nfdEl = optionElements[3]
    XCTAssertEqual(Array((attribute("data-display", in: nfdEl) ?? "").utf8), Array(nfdCafe.utf8))
    XCTAssertEqual(Array((attribute("data-display-fold", in: nfdEl) ?? "").utf8), Array("café".utf8))

    // Option 4: contextSegments folded into data-context-fold.
    let segEl = optionElements[4]
    XCTAssertEqual(Array((attribute("data-display-fold", in: segEl) ?? "").utf8), Array("poésie".utf8))
    XCTAssertEqual(
      Array((attribute("data-context-fold", in: segEl) ?? "").utf8),
      Array("français littérature".utf8)
    )
  }

  func testSearchKeyNormalizesNFDToNFCAndFoldsMultilingualCase() {
    XCTAssertEqual(Array(ComboboxView.searchKey("CafÉ").utf8), Array("café".utf8))
    XCTAssertEqual(Array(ComboboxView.searchKey("Cafe\u{0301}").utf8), Array("café".utf8))
    XCTAssertEqual(Array(ComboboxView.searchKey("  CAFÉ  ").utf8), Array("café".utf8))
    XCTAssertEqual(Array(ComboboxView.searchKey("Москва").utf8), Array("москва".utf8))
    XCTAssertEqual(Array(ComboboxView.searchKey("Ελλάδα").utf8), Array("ελλάδα".utf8))
    XCTAssertEqual(Array(ComboboxView.searchKey("ΕΛΛΆΔΑ").utf8), Array("ελλάδα".utf8))
    XCTAssertEqual(ComboboxView.searchKey("   "), "")
  }

  func testResolveValueMatchesMultilingualCaseAndCanonicalFormsAndCommitsUnderlyingID() {
    let options: [ComboboxView.Option] = [
      .init(value: "42", display: "CafÉ"),
      .init(value: "ru-msk", display: "Москва"),
      .init(value: "el-gr", display: "Ελλάδα"),
      .init(value: "nfd-99", display: "E\u{0301}cole"),
    ]

    // Concrete scenario: typing "café" matches "CafÉ" and commits "42".
    XCTAssertEqual(ComboboxView.resolveValue(typed: "café", options: options), "42")
    XCTAssertEqual(ComboboxView.resolveValue(typed: "CAFÉ", options: options), "42")
    XCTAssertEqual(ComboboxView.resolveValue(typed: "Cafe\u{0301}", options: options), "42")
    XCTAssertEqual(ComboboxView.resolveValue(typed: "  café  ", options: options), "42")

    // Cyrillic, Greek, and NFC query against NFD option display.
    XCTAssertEqual(ComboboxView.resolveValue(typed: "москва", options: options), "ru-msk")
    XCTAssertEqual(ComboboxView.resolveValue(typed: "МОСКВА", options: options), "ru-msk")
    XCTAssertEqual(ComboboxView.resolveValue(typed: "ελλάδα", options: options), "el-gr")
    XCTAssertEqual(ComboboxView.resolveValue(typed: "ΕΛΛΆΔΑ", options: options), "el-gr")
    XCTAssertEqual(ComboboxView.resolveValue(typed: "école", options: options), "nfd-99")

    // Unmatched free-text preserves trimmed original casing; original options stay untouched.
    XCTAssertEqual(ComboboxView.resolveValue(typed: "  Nouveau Café  ", options: options), "Nouveau Café")
    XCTAssertEqual(ComboboxView.resolveValue(typed: "   ", options: options), "")
    XCTAssertEqual(options[0].display, "CafÉ")
    XCTAssertEqual(options[0].value, "42")

    // Unicode whitespace (NBSP, narrow NBSP, ideographic space, line separators)
    // is trimmed identically before option matching and before returning unmatched text.
    let cityOptions: [ComboboxView.Option] = [
      .init(value: "42", display: "Paris")
    ]
    XCTAssertEqual(ComboboxView.trimWhitespace("\u{00A0}Paris\u{202F}"), "Paris")
    XCTAssertEqual(ComboboxView.trimWhitespace("\u{3000}\u{2028}New York\u{2029}\u{0085}"), "New York")
    XCTAssertEqual(ComboboxView.trimWhitespace("\u{00A0}\u{3000}\t "), "")
    XCTAssertEqual(ComboboxView.resolveValue(typed: "\u{00A0}Paris", options: cityOptions), "42")
    XCTAssertEqual(ComboboxView.resolveValue(typed: "\u{00A0}Lyon\u{3000}", options: cityOptions), "Lyon")
  }

  func testSSREmitsInitialValueAttributeForNativeFormReset() throws {
    let root = try renderElement {
      ComboboxView(
        id: "city",
        name: "city",
        label: "City",
        options: [
          .init(value: "42", display: "Paris"),
          .init(value: "99", display: "Lyon"),
        ],
        selectedValue: "42"
      ).build()
    }
    let hidden = try XCTUnwrap(
      descendants(of: root).first { attribute("data-combobox-value", in: $0) == "true" }
    )
    XCTAssertEqual(attribute("value", in: hidden), "42")
    XCTAssertEqual(attribute("data-initial-value", in: hidden), "42")
  }

  func testMatchesFiltersMultilingualDisplayAltDisplayAndContext() {
    // Empty / whitespace query matches everything.
    XCTAssertTrue(ComboboxView.matches(query: "", display: "CafÉ"))
    XCTAssertTrue(ComboboxView.matches(query: "   ", display: "CafÉ"))

    // Display matching across case and NFD/NFC.
    XCTAssertTrue(ComboboxView.matches(query: "café", display: "CafÉ"))
    XCTAssertTrue(ComboboxView.matches(query: "CAFÉ", display: "CafÉ"))
    XCTAssertTrue(ComboboxView.matches(query: "Cafe\u{0301}", display: "CafÉ"))
    XCTAssertTrue(ComboboxView.matches(query: "моск", display: "Москва"))
    XCTAssertTrue(ComboboxView.matches(query: "ελλά", display: "Ελλάδα"))
    XCTAssertTrue(ComboboxView.matches(query: "ΕΛΛΆ", display: "Ελλάδα"))

    // Alt-display and context matching.
    XCTAssertTrue(ComboboxView.matches(query: "über", display: "CafÉ", altDisplay: "Über-Café"))
    XCTAssertTrue(ComboboxView.matches(query: "français", display: "CafÉ", context: "Français"))
    XCTAssertFalse(ComboboxView.matches(query: "berlin", display: "CafÉ", altDisplay: "Über-Café", context: "Français"))

    // Verify client UTF-8 byte substring matching against SSR folded attributes agrees verbatim.
    let needle = ComboboxView.searchKey("Cafe\u{0301}")
    let displayFold = ComboboxView.searchKey("CafÉ")
    XCTAssertTrue(stringContains(displayFold, needle))
    XCTAssertTrue(stringEquals(displayFold, needle))
  }

  func testClientBranchUsesUnicodeBridgeAndFoldedAttributesWithoutASCIIOnlyCaseHelpers() throws {
    let packageRoot = URL(fileURLWithPath: #filePath)
      .deletingLastPathComponent()
      .deletingLastPathComponent()
      .deletingLastPathComponent()
    let comboboxURL = packageRoot
      .appendingPathComponent("Sources")
      .appendingPathComponent("WebComponents")
      .appendingPathComponent("ComboboxView.swift")
    let source = try String(contentsOf: comboboxURL, encoding: .utf8)

    XCTAssertTrue(source.contains("WebAPIs.stringCaseFold("))
    XCTAssertTrue(source.contains(#"foldedAttribute("display-fold", fallback: "display""#))
    XCTAssertTrue(source.contains(#"foldedAttribute("alt-display-fold", fallback: "alt-display""#))
    XCTAssertTrue(source.contains(#"foldedAttribute("context-fold", fallback: "context""#))

    // Client combobox matching must not regress to ASCII-only stringLowercased / stringContainsCaseInsensitive.
    let clientStart = try XCTUnwrap(source.range(of: "private final class ComboboxInstance"))
    let clientTail = String(source[clientStart.lowerBound...])
    XCTAssertFalse(clientTail.contains("stringLowercased("))
    XCTAssertFalse(clientTail.contains("stringContainsCaseInsensitive("))

    // Pre-hydration empty clears are detected via `!stringEquals(typed, defaultText)` without `!stringIsEmpty(typed)`.
    XCTAssertTrue(clientTail.contains("if !stringEquals(typed, defaultText)"))
    XCTAssertFalse(clientTail.contains("if !stringIsEmpty(typed), !stringEquals(typed, defaultText)"))

    // Native form reset reconciles hidden ID, visible text, and chosen markers together.
    XCTAssertTrue(clientTail.contains(#"window.addEventListener(\n        "reset""#) || clientTail.contains(#""reset""#))
    XCTAssertTrue(clientTail.contains("guard !event.defaultPrevented"))
    XCTAssertTrue(clientTail.contains("fileprivate func handleFormReset()"))
    XCTAssertTrue(clientTail.contains("ComboboxView.trimWhitespace("))
  }
}
