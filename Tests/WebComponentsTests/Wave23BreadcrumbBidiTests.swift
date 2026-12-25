import CSSBuilder
import DOMBuilder
import HTMLBuilder
import WebTypes
import XCTest
@testable import WebComponents

/// Wave 23 (WP-23D, Astra 6.3 Audit #28 Finding #24):
/// Verifies bidi isolation (`<bdi dir="auto">`) and optional `lang` propagation
/// on text items in `BreadcrumbView` across linked, current, and unlinked crumbs,
/// while leaving custom graphic crumbs untouched.
final class Wave23BreadcrumbBidiTests: XCTestCase {
  private func render(_ build: () -> DOM.Node) throws -> (root: DOM.Element, html: String) {
    var node: DOM.Node?
    _ = HTMLGlobalStyle.collecting { node = build() }
    let root = try XCTUnwrap(node as? DOM.Element)
    return (root, root.render())
  }

  private func attribute(_ name: String, in element: DOM.Element) -> String? {
    element.attributes.first { $0.0 == name }?.1
  }

  private func hasClass(_ className: String, in element: DOM.Element) -> Bool {
    guard let classes = attribute("class", in: element) else { return false }
    return classes.split(whereSeparator: \.isWhitespace).contains(Substring(className))
  }

  private func descendants(of element: DOM.Element) -> [DOM.Element] {
    var out: [DOM.Element] = []
    for child in element.children {
      if let childElement = child as? DOM.Element {
        out.append(childElement)
        out.append(contentsOf: descendants(of: childElement))
      }
    }
    return out
  }

  private func textContent(of element: DOM.Element) -> String {
    element.children.map { child in
      if let text = child as? DOM.Text { return text.content }
      if let nested = child as? DOM.Element { return textContent(of: nested) }
      return ""
    }.joined()
  }

  func testLinkedAndCurrentTextCrumbsWrapInBdiAutoWithOptionalLang() throws {
    let (root, html) = try render {
      BreadcrumbView(items: [
        .init(text: "Lexico-records", url: "/lexico-records"),
        .init(text: "Arabic", url: "/lexico-records/ara"),
        .init(text: "كتاب", url: "/lexico-records/ara/%D9%83%D8%AA%D8%A7%D8%A8", lang: "ar"),
        .init(text: "Noun", url: nil),
        .init(text: "ابن خلدون", lang: "ar"),
      ]).build()
    }

    let items = descendants(of: root).filter { $0.tag == "li" && hasClass("breadcrumb-item", in: $0) }
    XCTAssertEqual(items.count, 5)

    // Ancestor linked crumbs: `.breadcrumb-label` wraps `<bdi dir="auto">`.
    let linkedLabels = descendants(of: root).filter { hasClass("breadcrumb-label", in: $0) }
    XCTAssertEqual(linkedLabels.count, 3)

    let firstBdi = try XCTUnwrap(descendants(of: linkedLabels[0]).first { $0.tag == "bdi" })
    XCTAssertEqual(attribute("dir", in: firstBdi), "auto")
    XCTAssertNil(attribute("lang", in: firstBdi))
    XCTAssertEqual(textContent(of: firstBdi), "Lexico-records")

    let secondBdi = try XCTUnwrap(descendants(of: linkedLabels[1]).first { $0.tag == "bdi" })
    XCTAssertEqual(attribute("dir", in: secondBdi), "auto")
    XCTAssertNil(attribute("lang", in: secondBdi))
    XCTAssertEqual(textContent(of: secondBdi), "Arabic")

    let arabicTitleBdi = try XCTUnwrap(descendants(of: linkedLabels[2]).first { $0.tag == "bdi" })
    XCTAssertEqual(attribute("dir", in: arabicTitleBdi), "auto")
    XCTAssertEqual(attribute("lang", in: arabicTitleBdi), "ar")
    XCTAssertEqual(textContent(of: arabicTitleBdi), "كتاب")

    // Unlinked non-last crumb and last/current crumb: `.breadcrumb-current` wraps `<bdi dir="auto">`.
    let currents = descendants(of: root).filter { hasClass("breadcrumb-current", in: $0) }
    XCTAssertEqual(currents.count, 2)

    let unlinkedMiddleBdi = try XCTUnwrap(descendants(of: currents[0]).first { $0.tag == "bdi" })
    XCTAssertEqual(attribute("dir", in: unlinkedMiddleBdi), "auto")
    XCTAssertNil(attribute("lang", in: unlinkedMiddleBdi))
    XCTAssertEqual(textContent(of: unlinkedMiddleBdi), "Noun")

    let currentLastBdi = try XCTUnwrap(descendants(of: currents[1]).first { $0.tag == "bdi" })
    XCTAssertEqual(attribute("dir", in: currentLastBdi), "auto")
    XCTAssertEqual(attribute("lang", in: currentLastBdi), "ar")
    XCTAssertEqual(textContent(of: currentLastBdi), "ابن خلدون")

    XCTAssertTrue(html.contains(#"<bdi dir="auto" lang="ar">كتاب</bdi>"#))
    XCTAssertTrue(html.contains(#"<bdi dir="auto" lang="ar">ابن خلدون</bdi>"#))
  }

  func testEmptyOrWhitespaceLangIsOmittedAndGraphicCrumbsSkipBdi() throws {
    let logo = span { "LOGO" }.class("test-logo").build()
    let currentIcon = span { "ICON" }.class("test-icon").build()
    let (root, html) = try render {
      BreadcrumbView(items: [
        .init(text: "Home", label: logo, url: "/"),
        .init(text: "Empty lang", url: "/empty", lang: ""),
        .init(text: "Whitespace lang", url: "/ws", lang: "   "),
        .init(text: "A < B & C", url: "/esc", lang: " en "),
        .init(text: "Current Icon", label: currentIcon),
      ]).build()
    }

    let bdis = descendants(of: root).filter { $0.tag == "bdi" }
    XCTAssertEqual(bdis.count, 3, "Only text items without custom label nodes emit <bdi>")
    XCTAssertNil(attribute("lang", in: bdis[0]))
    XCTAssertNil(attribute("lang", in: bdis[1]))
    XCTAssertEqual(attribute("lang", in: bdis[2]), "en")
    XCTAssertEqual(attribute("dir", in: bdis[2]), "auto")
    XCTAssertEqual(textContent(of: bdis[2]), "A < B & C")

    XCTAssertTrue(html.contains("breadcrumb-graphic"))
    XCTAssertTrue(html.contains(#"<bdi dir="auto" lang="en">A &lt; B &amp; C</bdi>"#))
    XCTAssertFalse(html.contains(#"lang="""#))
  }
}
