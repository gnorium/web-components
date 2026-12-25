import DOMBuilder
import Foundation
import HTMLBuilder
import WebTypes
import XCTest
@testable import WebComponents

/// Wave 27 (WP-27C, Astra 6.3 Audit #32 Finding WIRE-09) + Wave 29 (WP-29B,
/// Audit #35 Finding #2):
/// Verifies that dialog-trigger `SearchBarView(openDialog: true)` renders a
/// single native `<button type="button" data-search-trigger="true" aria-haspopup="dialog">`
/// (with no `<input>` or duplicate trigger), while inline bars preserve
/// `data-search-trigger="false"` and the proper `<button type>`.
final class Wave27SearchTriggerTests: XCTestCase {
  private func render(_ build: () -> DOM.Node) throws -> (root: DOM.Element, html: String) {
    var node: DOM.Node?
    _ = HTMLGlobalStyle.collecting { node = build() }
    let root = try XCTUnwrap(node as? DOM.Element)
    return (root, root.render())
  }

  private func attribute(_ name: String, in element: DOM.Element) -> String? {
    element.attributes.first { $0.0 == name }?.1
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

  func testOpenDialogSearchBarRendersSingleNativeDialogTriggerButton() throws {
    let (root, html) = try render {
      SearchBarView(
        openDialog: true,
        class: "home",
        placeholder: "Search",
        ariaLabel: "Search",
        searchField: "q",
        searchEndpoint: "/search/suggest",
        resultUrlBase: "/search"
      ).build()
    }

    let nodes = descendants(of: root)
    XCTAssertNil(nodes.first { $0.tag == "input" })
    let buttons = nodes.filter { $0.tag == "button" }
    XCTAssertEqual(buttons.count, 1)
    let trigger = try XCTUnwrap(buttons.first)

    XCTAssertEqual(attribute("type", in: trigger), "button")
    XCTAssertEqual(attribute("class", in: trigger), "search-bar-trigger")
    XCTAssertEqual(attribute("data-search-trigger", in: trigger), "true")
    XCTAssertEqual(attribute("aria-haspopup", in: trigger), "dialog")
    XCTAssertEqual(attribute("aria-label", in: trigger), "Search")

    let directChildren = root.children.compactMap { $0 as? DOM.Element }
    XCTAssertEqual(directChildren.count, 1)
    XCTAssertEqual(
      directChildren.filter { attribute("data-search-trigger", in: $0) == "true" }.count,
      1
    )

    XCTAssertFalse(html.contains("<input"))
    XCTAssertTrue(html.contains(#"type="button""#))
    XCTAssertFalse(html.contains(#"type="submit""#))
    XCTAssertTrue(html.contains(#"aria-haspopup="dialog""#))
    XCTAssertEqual(html.components(separatedBy: #"data-search-trigger="true""#).count - 1, 1)
  }

  func testOpenDialogWithoutSuggestionsStillRendersSingleNativeDialogTriggerButton() throws {
    let (root, html) = try render {
      SearchBarView(
        openDialog: true,
        class: "home",
        placeholder: "Search",
        ariaLabel: "Search",
        searchField: "q",
        searchEndpoint: "/search/suggest",
        resultUrlBase: "/search",
        suggestions: false
      ).build()
    }

    let nodes = descendants(of: root)
    XCTAssertNil(nodes.first { $0.tag == "input" })
    let buttons = nodes.filter { $0.tag == "button" }
    XCTAssertEqual(buttons.count, 1)
    let trigger = try XCTUnwrap(buttons.first)

    XCTAssertEqual(attribute("type", in: trigger), "button")
    XCTAssertEqual(attribute("class", in: trigger), "search-bar-trigger")
    XCTAssertEqual(attribute("data-search-trigger", in: trigger), "true")
    XCTAssertEqual(attribute("aria-haspopup", in: trigger), "dialog")

    XCTAssertFalse(html.contains("<input"))
    XCTAssertTrue(html.contains(#"type="button""#))
    XCTAssertFalse(html.contains(#"type="submit""#))
    XCTAssertTrue(html.contains(#"aria-haspopup="dialog""#))
    XCTAssertEqual(html.components(separatedBy: #"data-search-trigger="true""#).count - 1, 1)
  }

  func testInlineSearchBarWithoutSuggestionsKeepsFalseTriggerAndSubmitButton() throws {
    let (root, html) = try render {
      SearchBarView(
        openDialog: false,
        class: "sidebar",
        placeholder: "Search title",
        ariaLabel: "Search biblio-records",
        searchField: "title",
        searchEndpoint: "",
        resultUrlBase: "/biblio-records",
        suggestions: false
      ).build()
    }

    let nodes = descendants(of: root)
    let input = try XCTUnwrap(nodes.first { $0.tag == "input" })
    let button = try XCTUnwrap(nodes.first { $0.tag == "button" })

    XCTAssertEqual(attribute("data-search-trigger", in: input), "false")
    XCTAssertNil(attribute("readonly", in: input))
    XCTAssertEqual(attribute("type", in: button), "submit")
    XCTAssertEqual(attribute("data-search-button", in: button), "true")
    XCTAssertEqual(attribute("data-search-trigger", in: button), "false")

    XCTAssertTrue(html.contains(#"type="submit""#))
    XCTAssertFalse(html.contains(#"data-search-trigger="true""#))
    XCTAssertEqual(html.components(separatedBy: #"data-search-trigger="false""#).count - 1, 2)
  }

  func testInlineSearchBarWithSuggestionsKeepsFalseTriggerAndButtonType() throws {
    let (root, html) = try render {
      SearchBarView(
        openDialog: false,
        class: "sidebar",
        placeholder: "Search entries",
        ariaLabel: "Search entries",
        searchField: "q",
        searchEndpoint: "/api/search",
        resultUrlBase: "/results",
        suggestions: true
      ).build()
    }

    let nodes = descendants(of: root)
    let input = try XCTUnwrap(nodes.first { $0.tag == "input" })
    let button = try XCTUnwrap(nodes.first { $0.tag == "button" })

    XCTAssertEqual(attribute("data-search-trigger", in: input), "false")
    XCTAssertNil(attribute("readonly", in: input))
    XCTAssertEqual(attribute("type", in: button), "button")
    XCTAssertEqual(attribute("data-search-button", in: button), "true")
    XCTAssertEqual(attribute("data-search-trigger", in: button), "false")

    XCTAssertTrue(html.contains(#"type="button""#))
    XCTAssertFalse(html.contains(#"type="submit""#))
    XCTAssertFalse(html.contains(#"data-search-trigger="true""#))
    XCTAssertEqual(html.components(separatedBy: #"data-search-trigger="false""#).count - 1, 2)
  }
}
