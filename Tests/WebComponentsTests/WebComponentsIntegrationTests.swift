import DOMBuilder
import DesignTokens
import DiffEngine
import HTMLBuilder
import SVGBuilder
import WebTypes
import XCTest
import XMLUtilities
@testable import WebComponents

/// Integration tests for `WebComponents`:
/// - `DiffView.lineCount` and rendered `DiffView(.passage)` parity on
///   `[A, B] * 65` vs `[B, A] * 65` (minimal 2-edit script via budgeted Myers).
/// - `DiffView(.rendered)` marks both complete old and new MathML
///   `.formula` spans `.diff-changed` when formula tokens differ.
/// - `SVG.Path` `Bool` arc flags serialize strictly as `"0"` / `"1"` in
///   migrated icon views (including `AnchorIconView`).
/// - `AnchorIconView` retains exact geometry and exports all 4 vector
///   shapes via `SVG.XMLDocument` even when rendered under `DOM.IconSprite`.
/// - `TEIView` emits stable `data-tei-column="<index>"` on
///   `.tei-column` containers and preserves ink/`currentColor`/typography rules.
/// - `SelectView(ariaRequired: true)` emits `aria-required="true"` and
///   `data-required="true"` with matching hidden input wiring.
/// - Synchronous DOM-holding structs instantiate cleanly without
///   redundant `: Sendable`.
final class WebComponentsIntegrationTests: XCTestCase {
  private func elements(in node: DOM.Node) -> [DOM.Element] {
    guard let element = node as? DOM.Element else { return [] }
    return [element] + element.children.flatMap { elements(in: $0) }
  }

  private func attribute(_ name: String, of element: DOM.Element) -> String? {
    element.attributes.first { $0.0 == name }?.1
  }

  private func hasClass(_ className: String, in element: DOM.Element) -> Bool {
    guard let classes = attribute("class", of: element) else { return false }
    return classes.split(whereSeparator: \.isWhitespace).contains { $0 == className }
  }

  private func countOccurrences(of needle: String, in haystack: String) -> Int {
    guard !needle.isEmpty else { return 0 }
    var count = 0
    var range = haystack.startIndex..<haystack.endIndex
    while let found = haystack.range(of: needle, range: range) {
      count += 1
      range = found.upperBound..<haystack.endIndex
    }
    return count
  }

  private func capture(_ build: () -> DOM.Node) throws -> (DOM.Element, String) {
    var node: DOM.Node?
    let sheets = HTMLGlobalStyle.collecting { node = build() }.currentStyleSheets()
    return (try XCTUnwrap(node as? DOM.Element), sheets.map(\.css).joined(separator: "\n"))
  }

  // MARK: - DiffView Parity & Atomic Formula Highlight

  func testDiffViewLineCountAndRenderedPassageMatchMinimalTwoEditScript() throws {
    let oldText = (0..<65).flatMap { _ in ["A", "B"] }.joined(separator: "\n")
    let newText = (0..<65).flatMap { _ in ["B", "A"] }.joined(separator: "\n")

    let counts = DiffView.lineCount(old: oldText, new: newText)
    XCTAssertEqual(counts.added, 1)
    XCTAssertEqual(counts.removed, 1)

    let root = try XCTUnwrap(DiffView(.passage(old: oldText, new: newText)).build() as? DOM.Element)
    let rows = elements(in: root).filter { hasClass("diff-row", in: $0) }
    let removed = rows.filter { attribute("data-diff-line", of: $0) == "removed" }.count
    let inserted = rows.filter { attribute("data-diff-line", of: $0) == "inserted" }.count
    let unchanged = rows.filter { attribute("data-diff-line", of: $0) == "unchanged" }.count

    XCTAssertEqual(removed, 1)
    XCTAssertEqual(inserted, 1)
    XCTAssertEqual(unchanged, 129)
  }

  func testRenderedDiffViewHighlightsWholeOldAndNewFormulas() throws {
    let oldFormula = TEIMath(
      display: false,
      content: [.token(name: "mi", attributes: [], runs: [.init(text: "x")])]
    )
    let newFormula = TEIMath(
      display: false,
      content: [
        .token(name: "mi", attributes: [], runs: [.init(text: "x")]),
        .token(name: "mi", attributes: [], runs: [.init(text: "y")]),
      ]
    )

    let oldLines = [
      DiffEngine.RenderedLine(
        tokens: [.init(kind: .formula, text: oldFormula.markup)],
        opensBlock: true,
        role: ""
      )
    ]
    let newLines = [
      DiffEngine.RenderedLine(
        tokens: [.init(kind: .formula, text: newFormula.markup)],
        opensBlock: true,
        role: ""
      )
    ]

    let root = try XCTUnwrap(DiffView(.rendered(old: oldLines, new: newLines)).build() as? DOM.Element)
    let removedRow = try XCTUnwrap(
      elements(in: root).first { attribute("data-diff-line", of: $0) == "removed" }
    )
    let insertedRow = try XCTUnwrap(
      elements(in: root).first { attribute("data-diff-line", of: $0) == "inserted" }
    )

    let removedChangedMath = elements(in: removedRow).filter {
      hasClass("diff-changed", in: $0) && elements(in: $0).contains { $0.tag == "math" }
    }
    let insertedChangedMath = elements(in: insertedRow).filter {
      hasClass("diff-changed", in: $0) && elements(in: $0).contains { $0.tag == "math" }
    }
    XCTAssertEqual(removedChangedMath.count, 1)
    XCTAssertEqual(insertedChangedMath.count, 1)
  }

  // MARK: - Icon Arc Booleans & AnchorIconView Sprite XML Export

  func testAnchorIconViewExportsExactGeometryUnderIconSprite() throws {
    var exportedXML = ""
    let renderedHTML = try DOM.IconSprite.renderingStandalone {
      let node = AnchorIconView(size: px(16)).build()
      if let svgEl = node as? SVG.SVGSVGElement {
        exportedXML = try svgEl.asXMLDocument().render()
      }
      return node.render()
    }

    // HTML sprite rendering emits `<symbol>` + `<use>`.
    XCTAssertTrue(renderedHTML.contains("<symbol"), renderedHTML)
    XCTAssertTrue(renderedHTML.contains("<use href=\"#"), renderedHTML)

    // XML export materializes all 4 shapes with exact untouched geometry and 0/1 arc flags.
    XCTAssertTrue(exportedXML.contains("viewBox=\"0 0 1024 1024\""), exportedXML)
    XCTAssertTrue(exportedXML.contains("stroke-width=\"93.09\""), exportedXML)
    XCTAssertEqual(countOccurrences(of: "<circle", in: exportedXML), 2, exportedXML)
    XCTAssertEqual(countOccurrences(of: "<path", in: exportedXML), 2, exportedXML)
    XCTAssertTrue(exportedXML.contains("r=\"465.45\""), exportedXML)
    XCTAssertTrue(exportedXML.contains("r=\"58\""), exportedXML)
    XCTAssertTrue(exportedXML.contains("stroke-width=\"70\""), exportedXML)
    XCTAssertTrue(exportedXML.contains("A 174.45,174.45 0 0 0 686.45,512"), exportedXML)
    XCTAssertFalse(exportedXML.contains("false"), exportedXML)
    XCTAssertFalse(exportedXML.contains("true"), exportedXML)
  }

  func testMigratedIconViewsEmitNumericSVGArcFlags() throws {
    let sampleIcons: [DOM.Node] = [
      BellIconView(size: px(16)).build(),
      QuoteIconView(size: px(16)).build(),
      SettingsIconView(size: px(16)).build(),
      UserRoundPenIconView(size: px(16)).build(),
    ]
    for node in sampleIcons {
      let html = node.render()
      XCTAssertTrue(html.contains("A "), html)
      XCTAssertFalse(html.contains(" true "), html)
      XCTAssertFalse(html.contains(" false "), html)
    }
  }

  // MARK: - TEIView Column Identity & Ink/Rule/Typography Preservation

  func testTEIViewEmitsColumnIndicesAndPreservesInkAndTypographyRules() throws {
    let tei = #"""
      <TEI><text><body>
        <pb n="1" facs="https://web-tests.invalid/iiif/1"/>
        <note place="foot" rend="align(justify)" style="column-gap:2em"><cb/>One<lb/>two<lb/><cb/>Three<lb/></note>
        <milestone unit="section" rend="rule" style="inline-size:10em"/>
      </body></text></TEI>
      """#
    let (root, css) = try capture { TEIView(teiXml: tei).build() }
    let columnGroups = elements(in: root).filter { hasClass("tei-columns", in: $0) }
    XCTAssertEqual(columnGroups.compactMap { attribute("data-tei-column-group", of: $0) }, ["1"])
    let columnEls = elements(in: root).filter { hasClass("tei-column", in: $0) }
    XCTAssertEqual(columnEls.count, 2)
    XCTAssertEqual(columnEls.compactMap { attribute("data-tei-column-group", of: $0) }, ["1", "1"])
    XCTAssertEqual(columnEls.compactMap { attribute("data-tei-column", of: $0) }, ["1", "2"])

    XCTAssertTrue(css.contains("border-block-start-color:currentcolor") || css.contains("border-block-start-color: currentcolor"), css)
    XCTAssertTrue(css.contains("word-spacing"), css)
    XCTAssertTrue(css.contains("[data-ink="), css)
  }

  // MARK: - SelectView Required Validation Attributes

  func testSelectViewEmitsRequiredAttributesOnlyWhenAriaRequired() throws {
    let requiredRoot = try XCTUnwrap(
      SelectView(
        id: "lang-select",
        name: "lang",
        menuItems: [.init(value: "en", label: "English")],
        ariaRequired: true
      ).build() as? DOM.Element
    )
    XCTAssertEqual(attribute("data-required", of: requiredRoot), "true")
    let requiredHandle = try XCTUnwrap(
      elements(in: requiredRoot).first { hasClass("select-handle", in: $0) }
    )
    XCTAssertEqual(attribute("aria-required", of: requiredHandle), "true")
    let hiddenInput = try XCTUnwrap(
      elements(in: requiredRoot).first { hasClass("select-hidden-input", in: $0) }
    )
    XCTAssertEqual(attribute("name", of: hiddenInput), "lang")
    XCTAssertEqual(attribute("value", of: hiddenInput), "")

    let optionalRoot = try XCTUnwrap(
      SelectView(
        id: "opt-select",
        name: "opt",
        menuItems: [.init(value: "a", label: "A")]
      ).build() as? DOM.Element
    )
    XCTAssertNil(attribute("data-required", of: optionalRoot))
    let optionalHandle = try XCTUnwrap(
      elements(in: optionalRoot).first { hasClass("select-handle", in: $0) }
    )
    XCTAssertNil(attribute("aria-required", of: optionalHandle))
  }

  // MARK: - Non-Sendable Synchronous DOM-Holding View Structs

  func testDOMHoldingStructsBuildCleanly() throws {
    let marker = DOM.Text("x")
    let crumb = BreadcrumbView(items: [.init(label: marker)]).build()
    let group = ButtonGroupView(buttons: [.init(value: "v", label: "L", icon: marker)]).build()
    let dialog = DialogView(
      title: "T",
      primaryAction: .init(label: "OK", icon: marker),
      body: { marker }
    ).build()
    let menu = MenuButtonView(
      buttonLabel: "M",
      menuItems: [.init(value: "v", label: "L", icon: marker)]
    ).build()
    let slots = OutlinerView.Slots(handle: marker, diff: marker)
    let tab = TabView(name: "t") { marker }
    let table = TableView(
      captionContent: "C",
      columns: [.init(id: "k", label: "K")],
      data: [.init(cells: [.init("k", marker)])]
    ).build()
    let toggle = ToggleButtonGroupView(
      buttons: [.init(value: "v", label: "L", icon: marker)]
    ).build()

    XCTAssertNotNil(slots.handle)
    XCTAssertNotNil(crumb)
    XCTAssertNotNil(group)
    XCTAssertNotNil(dialog)
    XCTAssertNotNil(menu)
    XCTAssertEqual(tab.name, "t")
    XCTAssertNotNil(table)
    XCTAssertNotNil(toggle)
  }
}
