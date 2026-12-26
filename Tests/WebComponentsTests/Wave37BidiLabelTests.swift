import DOMBuilder
import HTMLBuilder
import XCTest
@testable import WebComponents

/// Wave 37 (`WP-37F`, Finding #9 [P2]):
/// Verifies bidirectional isolation (`<bdi dir="auto">`) on `BreadcrumbLabelView`
/// and `RecordLabelView` while preserving CSS classes, attribute ordering
/// (`class="breadcrumb-label-context">`), and structural separators outside `<bdi>`.
final class Wave37BidiLabelTests: XCTestCase {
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

  private func textContent(of node: DOM.Node) -> String {
    if let text = node as? DOM.Text { return text.content }
    if let element = node as? DOM.Element { return element.children.map(textContent(of:)).joined() }
    if let fragment = node as? DOM.DocumentFragment { return fragment.children.map(textContent(of:)).joined() }
    return ""
  }

  // MARK: - BreadcrumbLabelView

  func testBreadcrumbLabelViewIsolatesContextAndTextWithDirAutoBeforeClass() throws {
    let node = BreadcrumbLabelView(context: "Arabic", text: "المقدمة").build()
    let root = try XCTUnwrap(node as? DOM.Element)
    XCTAssertTrue(hasClass("breadcrumb-label-view", in: root))

    let bdis = descendants(of: root).filter { $0.tag == "bdi" }
    XCTAssertEqual(bdis.count, 2)

    let contextEl = bdis[0]
    XCTAssertEqual(attribute("dir", in: contextEl), "auto")
    XCTAssertEqual(attribute("class", in: contextEl), "breadcrumb-label-context")
    XCTAssertEqual(textContent(of: contextEl), "Arabic")

    let textEl = bdis[1]
    XCTAssertEqual(attribute("dir", in: textEl), "auto")
    XCTAssertEqual(attribute("class", in: textEl), "breadcrumb-label-text")
    XCTAssertEqual(textContent(of: textEl), "المقدمة")

    // Separator sits outside <bdi> as a direct sibling under the root span.
    let separators = root.children.compactMap { $0 as? DOM.Element }.filter { hasClass("breadcrumb-separator-view", in: $0) }
    XCTAssertEqual(separators.count, 1)
    XCTAssertTrue(bdis.allSatisfy { descendants(of: $0).allSatisfy { !hasClass("breadcrumb-separator-view", in: $0) } })

    // Attribute order keeps `class="breadcrumb-label-context">` and `class="breadcrumb-label-text">` intact.
    let html = root.render()
    XCTAssertTrue(
      html.contains(#"<bdi dir="auto" class="breadcrumb-label-context">Arabic</bdi>"#),
      html
    )
    XCTAssertTrue(
      html.contains(#"<bdi dir="auto" class="breadcrumb-label-text">المقدمة</bdi>"#),
      html
    )
  }

  func testBreadcrumbLabelViewHandlesMultiContextsAndSkipsEmptySegments() throws {
    let root = try XCTUnwrap(
      BreadcrumbLabelView(contexts: ["Arabic", "", "التاريخ"], text: "المقدمة").build() as? DOM.Element
    )
    let bdis = descendants(of: root).filter { $0.tag == "bdi" }
    XCTAssertEqual(bdis.count, 3)
    XCTAssertEqual(bdis.map(textContent(of:)), ["Arabic", "التاريخ", "المقدمة"])
    XCTAssertTrue(bdis.allSatisfy { attribute("dir", in: $0) == "auto" })
    XCTAssertEqual(bdis.prefix(2).compactMap { attribute("class", in: $0) }, ["breadcrumb-label-context", "breadcrumb-label-context"])
    XCTAssertEqual(attribute("class", in: bdis[2]), "breadcrumb-label-text")
  }

  // MARK: - RecordLabelView

  func testRecordLabelViewIsolatesTitleAndMultiSegmentRTLMetaOutsideSeparators() throws {
    let root = try XCTUnwrap(
      RecordLabelView(
        kind: "Biblio-record",
        context: "Arabic",
        text: "المقدمة",
        meta: ["History", "ابن خلدون", "2"],
        url: "/biblio-records/ara/muqaddimah/history"
      ).build() as? DOM.Element
    )

    let all = descendants(of: root)
    let link = try XCTUnwrap(all.first { $0.tag == "a" })
    XCTAssertEqual(attribute("href", in: link), "/biblio-records/ara/muqaddimah/history")
    let titleBdis = descendants(of: link).filter { $0.tag == "bdi" }
    XCTAssertEqual(titleBdis.map(textContent(of:)), ["Arabic", "المقدمة"])
    XCTAssertTrue(titleBdis.allSatisfy { attribute("dir", in: $0) == "auto" })

    let metaEl = try XCTUnwrap(all.first { hasClass("record-label-meta", in: $0) })
    let kindEl = try XCTUnwrap(metaEl.children.compactMap { $0 as? DOM.Element }.first { hasClass("record-label-kind", in: $0) })
    XCTAssertEqual(kindEl.tag, "span")
    XCTAssertEqual(textContent(of: kindEl), "Biblio-record")
    XCTAssertNil(attribute("dir", in: kindEl))

    let metaBdis = metaEl.children.compactMap { $0 as? DOM.Element }.filter { $0.tag == "bdi" }
    XCTAssertEqual(metaBdis.map(textContent(of:)), ["History", "ابن خلدون", "2"])
    XCTAssertTrue(metaBdis.allSatisfy { attribute("dir", in: $0) == "auto" })

    // Middle-dot and chevron separators sit directly in `.record-label-meta`, never inside `<bdi>`.
    let directMetaText = metaEl.children.compactMap { ($0 as? DOM.Text)?.content }
    XCTAssertTrue(directMetaText.contains("\u{00A0}\u{00B7}\u{00A0}"), "\(directMetaText)")
    let metaSeparators = metaEl.children.compactMap { $0 as? DOM.Element }.filter { hasClass("breadcrumb-separator-view", in: $0) }
    XCTAssertEqual(metaSeparators.count, 2)
    XCTAssertTrue(metaBdis.allSatisfy { descendants(of: $0).allSatisfy { !hasClass("breadcrumb-separator-view", in: $0) } })
  }

  func testRecordLabelViewWithoutContextIsolatesBareTitleBothUnlinkedAndLinked() throws {
    let unlinked = try XCTUnwrap(
      RecordLabelView(context: "", text: "שלום", meta: ["Noun", "שלום עליכם"]).build() as? DOM.Element
    )
    let unlinkedTitle = try XCTUnwrap(descendants(of: unlinked).first { hasClass("record-label-title", in: $0) })
    let unlinkedBdi = try XCTUnwrap(unlinkedTitle.children.first as? DOM.Element)
    XCTAssertEqual(unlinkedBdi.tag, "bdi")
    XCTAssertEqual(attribute("dir", in: unlinkedBdi), "auto")
    XCTAssertEqual(textContent(of: unlinkedBdi), "שלום")

    let linked = try XCTUnwrap(
      RecordLabelView(context: "", text: "שלום", meta: [], url: "/lexico-records/heb/shalom/noun", edgeFade: true)
        .build() as? DOM.Element
    )
    let anchor = try XCTUnwrap(descendants(of: linked).first { $0.tag == "a" })
    let linkedBdi = try XCTUnwrap(anchor.children.first as? DOM.Element)
    XCTAssertEqual(linkedBdi.tag, "bdi")
    XCTAssertEqual(attribute("dir", in: linkedBdi), "auto")
    XCTAssertEqual(textContent(of: linkedBdi), "שלום")
  }
}
