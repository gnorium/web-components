import DOMBuilder
import DiffEngine
import HTMLBuilder
import XCTest
@testable import WebComponents

/// Verifies `DiffView(.rendered(...))` preserves figure region indicators,
/// break-kind markers, and combined tooltips when structural metadata changes
/// alongside textual whitespace reflow or look-alike edits.
final class DiffViewRegionReflowTests: XCTestCase {

  private func attribute(_ name: String, in element: DOM.Element) -> String? {
    element.attributes.first { $0.0 == name }?.1
  }

  private func descendants(of element: DOM.Element) -> [DOM.Element] {
    var out: [DOM.Element] = [element]
    for child in element.children {
      if let childElement = child as? DOM.Element {
        out.append(contentsOf: descendants(of: childElement))
      }
    }
    return out
  }

  private func hasClass(_ className: String, in element: DOM.Element) -> Bool {
    guard let classes = attribute("class", in: element) else { return false }
    return classes.split(whereSeparator: \.isWhitespace).contains { $0 == className }
  }

  func testRenderedDiffViewPreservesFigureRegionChangedAcrossAdjacentWhitespaceReflow() throws {
    let old = [
      DiffEngine.RenderedLine(
        tokens: [.init(kind: .figure, text: "Device", style: ["region 1,1,2,2"])],
        opensBlock: true, role: "figure"),
      DiffEngine.RenderedLine(tokens: [.init(text: "a  b")], opensBlock: true, role: ""),
    ]
    let new = [
      DiffEngine.RenderedLine(
        tokens: [.init(kind: .figure, text: "Device", style: ["region 1,1,3,2"])],
        opensBlock: true, role: "figure"),
      DiffEngine.RenderedLine(tokens: [.init(text: "a b")], opensBlock: true, role: ""),
    ]

    let root = try XCTUnwrap(DiffView(.rendered(old: old, new: new)).build() as? DOM.Element)
    let html = root.render()

    XCTAssertTrue(html.contains("[Figure: Device—region changed]"), html)
    let figureSpans = descendants(of: root).filter { hasClass("diff-figure", in: $0) }
    XCTAssertEqual(figureSpans.count, 2)
    for figSpan in figureSpans {
      XCTAssertTrue(hasClass("diff-changed", in: figSpan))
      XCTAssertEqual(attribute("title", in: figSpan), "Figure region changed")
    }

    // Adjacent whitespace-reflow line still marks its changed spaces with "Spacing changed".
    let spacingSpans = descendants(of: root).filter {
      hasClass("diff-changed", in: $0) && attribute("data-blank", in: $0) == "true"
    }
    XCTAssertEqual(spacingSpans.count, 2)
    for sp in spacingSpans {
      XCTAssertEqual(attribute("title", in: sp), "Spacing changed")
    }
  }

  func testRenderedDiffViewShowsCombinedTooltipForSimultaneousSpacingAndRegionChange() throws {
    let old = [
      DiffEngine.RenderedLine(
        tokens: [.init(kind: .figure, text: "Fig  1", style: ["region 1,1,2,2"])],
        opensBlock: true, role: "figure")
    ]
    let new = [
      DiffEngine.RenderedLine(
        tokens: [.init(kind: .figure, text: "Fig 1", style: ["region 1,1,3,2"])],
        opensBlock: true, role: "figure")
    ]

    let root = try XCTUnwrap(DiffView(.rendered(old: old, new: new)).build() as? DOM.Element)
    let html = root.render()

    XCTAssertTrue(html.contains("[Figure: Fig  1—region changed]"), html)
    XCTAssertTrue(html.contains("[Figure: Fig 1—region changed]"), html)
    let figureSpans = descendants(of: root).filter { hasClass("diff-figure", in: $0) }
    XCTAssertEqual(figureSpans.count, 2)
    for figSpan in figureSpans {
      XCTAssertTrue(hasClass("diff-changed", in: figSpan))
      XCTAssertEqual(attribute("title", in: figSpan), "Spacing changed; Figure region changed")
    }
  }

  func testRenderedDiffViewShowsBreakMarkerAndCombinedTooltipForBreakKindAndSpacing() throws {
    let old = [
      DiffEngine.RenderedLine(tokens: [.init(text: "a  b")], opensBlock: true, role: "")
    ]
    let new = [
      DiffEngine.RenderedLine(tokens: [.init(text: "a b")], opensBlock: false, role: "")
    ]

    let root = try XCTUnwrap(DiffView(.rendered(old: old, new: new)).build() as? DOM.Element)
    let breakSpans = descendants(of: root).filter { hasClass("diff-break", in: $0) }
    XCTAssertEqual(breakSpans.count, 2)
    XCTAssertEqual(attribute("title", in: breakSpans[0]), "Paragraph break")
    XCTAssertEqual(attribute("title", in: breakSpans[1]), "Line break")

    let changedSpaces = descendants(of: root).filter {
      hasClass("diff-changed", in: $0) && attribute("data-blank", in: $0) == "true"
    }
    XCTAssertEqual(changedSpaces.count, 2)
    XCTAssertEqual(attribute("title", in: changedSpaces[0]), "Spacing changed; Paragraph break")
    XCTAssertEqual(attribute("title", in: changedSpaces[1]), "Spacing changed; Line break")
  }

  func testRenderedDiffViewHandlesEmptyCaptionFigureAndUnchangedRegionSpacing() throws {
    // Empty caption with changed region renders clean "[Figure—region changed]".
    let oldEmpty = [
      DiffEngine.RenderedLine(
        tokens: [.init(kind: .figure, text: "", style: ["region 1,1,2,2"])],
        opensBlock: true, role: "figure")
    ]
    let newEmpty = [
      DiffEngine.RenderedLine(
        tokens: [.init(kind: .figure, text: "", style: ["region 1,1,3,2"])],
        opensBlock: true, role: "figure")
    ]
    let emptyHTML = DiffView(.rendered(old: oldEmpty, new: newEmpty)).build().render()
    XCTAssertTrue(emptyHTML.contains("[Figure—region changed]"), emptyHTML)
    XCTAssertFalse(emptyHTML.contains("[Figure: —region changed]"), emptyHTML)

    // Caption spacing edit with unchanged region does NOT claim "region changed".
    let oldUnchanged = [
      DiffEngine.RenderedLine(
        tokens: [.init(kind: .figure, text: "Fig  1", style: ["region 1,1,2,2"])],
        opensBlock: true, role: "figure")
    ]
    let newUnchanged = [
      DiffEngine.RenderedLine(
        tokens: [.init(kind: .figure, text: "Fig 1", style: ["region 1,1,2,2"])],
        opensBlock: true, role: "figure")
    ]
    let unchangedHTML = DiffView(.rendered(old: oldUnchanged, new: newUnchanged)).build().render()
    XCTAssertTrue(unchangedHTML.contains("[Figure: Fig  1]"), unchangedHTML)
    XCTAssertTrue(unchangedHTML.contains("[Figure: Fig 1]"), unchangedHTML)
    XCTAssertFalse(unchangedHTML.contains("region changed"), unchangedHTML)
  }

  func testDiffViewUsesLogicalRowBlockSizeAndVerticalSignInlineSize() {
    let css = HTMLGlobalStyle.collecting {
      _ = DiffView(.rendered(
        old: [DiffEngine.RenderedLine(tokens: [.init(text: "天地")], opensBlock: true, role: "")],
        new: [DiffEngine.RenderedLine(tokens: [.init(text: "玄黄")], opensBlock: true, role: "")]
      ), writingMode: "vertical-rl").build()
    }.currentStyleSheets().map(\.css).joined(separator: "\n")
    XCTAssertTrue(css.contains("min-block-size:"), css)
    XCTAssertTrue(css.contains("inline-size:"), css)
    XCTAssertTrue(css.contains("[data-writing-mode='vertical-rl'] > .diff-lines .diff-sign"), css)
  }
}
