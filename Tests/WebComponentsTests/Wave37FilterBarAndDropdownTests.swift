import CSSBuilder
import DOMBuilder
import DesignTokens
import HTMLBuilder
import WebTypes
import XCTest
@testable import WebComponents

final class Wave37FilterBarAndDropdownTests: XCTestCase {
  private func captureSheets(_ build: () -> DOM.Node) throws -> (DOM.Element, [(owner: String, css: String)]) {
    var node: DOM.Node?
    let sheets = HTMLGlobalStyle.collecting { node = build() }.currentStyleSheets()
    return (try XCTUnwrap(node as? DOM.Element), sheets)
  }

  private func capture(_ build: () -> DOM.Node) throws -> (DOM.Element, String) {
    let (element, sheets) = try captureSheets(build)
    return (element, sheets.map(\.css).joined(separator: "\n"))
  }

  private func attribute(_ name: String, in element: DOM.Element) -> String? {
    element.attributes.first { $0.0 == name }?.1
  }

  private func hasClass(_ className: String, in element: DOM.Element) -> Bool {
    guard let classes = attribute("class", in: element) else { return false }
    return classes.split(whereSeparator: \.isWhitespace).contains(Substring(className))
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

  private func compactCSS(_ css: String) -> String {
    css
      .replacingOccurrences(of: "\n", with: " ")
      .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
      .replacingOccurrences(of: ": ", with: ":")
      .replacingOccurrences(of: "; ", with: ";")
      .replacingOccurrences(of: " {", with: "{")
      .replacingOccurrences(of: "{ ", with: "{")
      .replacingOccurrences(of: " }", with: "}")
      .replacingOccurrences(of: ", ", with: ",")
  }

  // MARK: - Group 1: Finding #8 — FilterBarView DOM/keyboard order & grid placement

  func testFilterBarRendersApplyLastInGridWithDesktopGridPinningAndMobileAutoReset() throws {
    let schema: [FilterField] = [
      .text(name: "title", label: "Title", placeholder: "Title"),
      .select(
        name: "class",
        label: "Class",
        options: [
          (value: "play", label: "Play"),
          (value: "treatise", label: "Treatise"),
        ]),
    ]

    let (root, sheets) = try captureSheets {
      FilterBarView(
        action: "/biblio-records",
        schema: schema,
        activeFilters: [
          (name: "title", value: "Hamlet"),
          (name: "class", value: "play"),
        ]
      ).build()
    }

    let all = descendants(of: root)
    let grid = try XCTUnwrap(all.first { hasClass("filter-bar-grid", in: $0) })
    let directChildren = grid.children.compactMap { $0 as? DOM.Element }

    // 2 filter rows followed by Apply as the last direct child of `.filter-bar-grid`.
    XCTAssertEqual(directChildren.count, 3)
    XCTAssertTrue(hasClass("filter-bar-row", in: directChildren[0]))
    XCTAssertTrue(hasClass("filter-bar-row", in: directChildren[1]))
    XCTAssertTrue(hasClass("filter-bar-apply", in: directChildren[2]))
    XCTAssertEqual(directChildren[2].tag, "button")
    XCTAssertEqual(attribute("type", in: directChildren[2]), "submit")

    // `.filter-bar-apply` must NEVER sit inside any `.filter-bar-row`.
    let rows = all.filter { hasClass("filter-bar-row", in: $0) }
    XCTAssertEqual(rows.count, 2)
    for row in rows {
      XCTAssertTrue(
        descendants(of: row).filter { hasClass("filter-bar-apply", in: $0) }.isEmpty,
        "Apply button must not be nested inside a .filter-bar-row")
    }

    // Exactly one Apply button exists in the entire filter bar.
    let applyButtons = all.filter { hasClass("filter-bar-apply", in: $0) }
    XCTAssertEqual(applyButtons.count, 1)

    // Verify FilterBarView's own CSS rules: desktop pins Apply to (col 4, row 1),
    // mobile resets to auto, and zero `order: 1` reordering exists.
    let filterBarSheet = try XCTUnwrap(sheets.first { $0.css.contains(".filter-bar-grid") })
    let filterBarCSS = filterBarSheet.css
    let compact = compactCSS(filterBarCSS)
    XCTAssertFalse(compact.contains("order:1"), filterBarCSS)
    XCTAssertFalse(compact.contains("order:"), filterBarCSS)

    let mediaMarker = "@media (max-width:768px){"
    let mediaRange = try XCTUnwrap(compact.range(of: mediaMarker), filterBarCSS)
    let beforeMedia = String(compact[..<mediaRange.lowerBound])
    let mediaBlock = String(compact[mediaRange.lowerBound...])

    XCTAssertTrue(
      beforeMedia.contains(".filter-bar-grid .filter-bar-apply{grid-column:4;grid-row:1;}"),
      filterBarCSS)
    XCTAssertTrue(
      mediaBlock.contains(
        ".filter-bar-grid .filter-bar-apply{grid-column:auto !important;grid-row:auto !important;}"),
      filterBarCSS)
  }

  // MARK: - Group 2: Finding #12 — Required DropdownView error message ID & alert role

  func testRequiredDropdownEmitsIdentifiedAlertMessageAndOptionalOmitsIt() throws {
    let options = [
      DropdownView.DropdownOption(value: "play", display: "Play"),
      DropdownView.DropdownOption(value: "treatise", display: "Treatise"),
    ]

    let (requiredRoot, _) = try capture {
      DropdownView(
        id: "work-class",
        name: "class",
        label: "Class",
        options: options,
        required: true
      ).build()
    }
    let requiredAll = descendants(of: requiredRoot)

    let message = try XCTUnwrap(requiredAll.first { hasClass("dropdown-required-message", in: $0) })
    XCTAssertEqual(attribute("id", in: message), "work-class-required-message")
    XCTAssertEqual(attribute("role", in: message), "alert")

    let trigger = try XCTUnwrap(requiredAll.first { attribute("id", in: $0) == "work-class-trigger" })
    XCTAssertNil(attribute("aria-invalid", in: trigger))
    XCTAssertNil(attribute("aria-describedby", in: trigger))

    let (optionalRoot, _) = try capture {
      DropdownView(
        id: "optional-class",
        name: "class",
        label: "Class",
        options: options,
        required: false
      ).build()
    }
    XCTAssertNil(descendants(of: optionalRoot).first { hasClass("dropdown-required-message", in: $0) })
  }

  // MARK: - Group 3: Finding #12 — DropdownValidationARIA.updatingDescribedBy

  func testDropdownValidationARIAUpdatingDescribedByPreservesUnrelatedTokens() {
    let errorID = "work-class-required-message"

    // Adding onto nil or blank creates a single token.
    XCTAssertEqual(
      DropdownValidationARIA.updatingDescribedBy(nil, token: errorID, include: true),
      errorID)
    XCTAssertEqual(
      DropdownValidationARIA.updatingDescribedBy("", token: errorID, include: true),
      errorID)
    XCTAssertEqual(
      DropdownValidationARIA.updatingDescribedBy("   ", token: errorID, include: true),
      errorID)

    // Adding onto existing hint appends without duplicating on repeat calls.
    let combined = DropdownValidationARIA.updatingDescribedBy("hint-id", token: errorID, include: true)
    XCTAssertEqual(combined, "hint-id \(errorID)")
    XCTAssertEqual(
      DropdownValidationARIA.updatingDescribedBy(combined, token: errorID, include: true),
      "hint-id \(errorID)")

    // Preserves order if already present earlier in the token list without duplication.
    XCTAssertEqual(
      DropdownValidationARIA.updatingDescribedBy("\(errorID) hint-id \(errorID)", token: errorID, include: true),
      "\(errorID) hint-id")

    // Removing keeps unrelated tokens intact.
    XCTAssertEqual(
      DropdownValidationARIA.updatingDescribedBy("hint-id \(errorID)", token: errorID, include: false),
      "hint-id")
    XCTAssertEqual(
      DropdownValidationARIA.updatingDescribedBy("hint-a \(errorID) hint-b", token: errorID, include: false),
      "hint-a hint-b")

    // Removing the sole token returns nil so aria-describedby is removed cleanly.
    XCTAssertNil(DropdownValidationARIA.updatingDescribedBy(errorID, token: errorID, include: false))
    XCTAssertNil(DropdownValidationARIA.updatingDescribedBy(nil, token: errorID, include: false))
    XCTAssertEqual(
      DropdownValidationARIA.updatingDescribedBy("hint-id", token: errorID, include: false),
      "hint-id")
  }
}
