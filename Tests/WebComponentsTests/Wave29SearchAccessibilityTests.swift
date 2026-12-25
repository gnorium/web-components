import CSSBuilder
import DOMBuilder
import DesignTokens
import Foundation
import HTMLBuilder
import WebTypes
import XCTest
@testable import WebComponents

/// Wave 29 (WP-29B, Astra 6.3 Audit #35 Findings #2, #4, #9, #27):
/// Verifies SearchBarView native dialog trigger + hoisted stylesheet emission,
/// TypeaheadSearchView combobox/listbox ARIA contract, SearchMenuView inner
/// close button and 4px grid spacing compliance.
final class Wave29SearchAccessibilityTests: XCTestCase {
  private func capture(_ build: () -> DOM.Node) throws -> (root: DOM.Element, html: String, css: String) {
    var node: DOM.Node?
    let sheets = HTMLGlobalStyle.collecting { node = build() }.currentStyleSheets()
    let root = try XCTUnwrap(node as? DOM.Element)
    return (root, root.render(), sheets.map(\.css).joined(separator: "\n"))
  }

  private func attribute(_ name: String, in element: DOM.Element) -> String? {
    element.attributes.first { $0.0 == name }?.1
  }

  private func hasClass(_ className: String, in element: DOM.Element) -> Bool {
    guard let classes = attribute("class", in: element) else { return false }
    return classes.split(whereSeparator: \.isWhitespace).contains(Substring(className))
  }

  private func descendants(of element: DOM.Element) -> [DOM.Element] {
    var found: [DOM.Element] = [element]
    for child in element.children {
      if let childElement = child as? DOM.Element {
        found.append(contentsOf: descendants(of: childElement))
      }
    }
    return found
  }

  // MARK: - Findings #2 & #27: SearchBarView single trigger + hoisted CSS + 4px grid

  func testOpenDialogSearchBarRendersSingleNativeTriggerAndHoistsAllModeCSS() throws {
    let (root, _, openCSS) = try capture {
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
    let (_, _, inlineCSS) = try capture {
      SearchBarView(
        openDialog: false,
        class: "sidebar",
        placeholder: "Search",
        ariaLabel: "Search"
      ).build()
    }

    let nodes = descendants(of: root)
    XCTAssertNil(nodes.first { $0.tag == "input" })

    let buttons = nodes.filter { $0.tag == "button" }
    XCTAssertEqual(buttons.count, 1)
    let trigger = try XCTUnwrap(buttons.first)
    XCTAssertEqual(attribute("type", in: trigger), "button")
    XCTAssertTrue(hasClass("search-bar-trigger", in: trigger))
    XCTAssertEqual(attribute("data-search-trigger", in: trigger), "true")
    XCTAssertEqual(attribute("aria-haspopup", in: trigger), "dialog")
    XCTAssertEqual(attribute("aria-label", in: trigger), "Search")

    let triggerText = try XCTUnwrap(nodes.first { hasClass("search-bar-trigger-text", in: $0) })
    XCTAssertEqual(triggerText.render(), #"<span class="search-bar-trigger-text">Search</span>"#)

    let triggerIcon = try XCTUnwrap(nodes.first { hasClass("search-bar-trigger-icon", in: $0) })
    XCTAssertEqual(attribute("aria-hidden", in: triggerIcon), "true")

    // StyleSheetEmitter invariant: openDialog: true emits CSS for both trigger and inline modes.
    XCTAssertTrue(openCSS.contains(".search-bar-trigger"), openCSS)
    XCTAssertTrue(openCSS.contains(".search-bar-trigger:focus-visible"), openCSS)
    XCTAssertTrue(openCSS.contains("var(--border-color-blue-focus)"), openCSS)
    XCTAssertTrue(openCSS.contains(".search-bar-input"), openCSS)
    XCTAssertTrue(openCSS.contains(".search-bar-button"), openCSS)
    XCTAssertTrue(openCSS.contains(".search-bar-suggestions"), openCSS)
    XCTAssertEqual(openCSS, inlineCSS)

    // Finding #27: 4px grid tokens (no 0.5rem, no --spacing-2).
    XCTAssertTrue(openCSS.contains("padding-inline-start: var(--spacing-8)"), openCSS)
    XCTAssertFalse(openCSS.contains("0.5rem"), openCSS)
    let suggestionLinkRule = try XCTUnwrap(
      openCSS.components(separatedBy: "}").first { $0.contains(".search-bar-suggestion-link {") }
    )
    XCTAssertTrue(suggestionLinkRule.contains("gap: var(--spacing-4)"), suggestionLinkRule)
    XCTAssertFalse(openCSS.contains("var(--spacing-2)"), openCSS)
  }

  // MARK: - Finding #4: TypeaheadSearchView combobox & listbox ARIA contract

  func testTypeaheadSearchAlwaysEmitsComboboxInputAndMatchingListbox() throws {
    let (emptyRoot, _, css) = try capture {
      TypeaheadSearchView(
        id: "global-search",
        formAction: "/search",
        placeholder: "Search title"
      ).build()
    }

    let emptyNodes = descendants(of: emptyRoot)
    let input = try XCTUnwrap(emptyNodes.first { $0.tag == "input" && hasClass("search-input", in: $0) })
    XCTAssertEqual(attribute("role", in: input), "combobox")
    XCTAssertEqual(attribute("aria-autocomplete", in: input), "list")
    XCTAssertEqual(attribute("aria-controls", in: input), "global-search-listbox")
    XCTAssertEqual(attribute("aria-expanded", in: input), "false")

    let listbox = try XCTUnwrap(emptyNodes.first { hasClass("typeahead-search-menu", in: $0) })
    XCTAssertEqual(listbox.tag, "div")
    XCTAssertEqual(attribute("id", in: listbox), "global-search-listbox")
    XCTAssertEqual(attribute("role", in: listbox), "listbox")
    XCTAssertEqual(attribute("aria-label", in: listbox), "Search results")
    XCTAssertEqual(attribute("data-open", in: listbox), "false")
    XCTAssertEqual(attribute("hidden", in: listbox), "hidden")

    XCTAssertTrue(css.contains(".typeahead-search-menu[data-open='false']"), css)
    XCTAssertTrue(css.contains(".typeahead-search-menu[hidden]"), css)

    let (populatedRoot, _, _) = try capture {
      TypeaheadSearchView(
        id: "populated-search",
        formAction: "/search",
        searchResults: [
          TypeaheadSearchView.SearchResult(value: "hamlet", label: "Hamlet")
        ]
      ).build()
    }
    let populatedListbox = try XCTUnwrap(
      descendants(of: populatedRoot).first { hasClass("typeahead-search-menu", in: $0) }
    )
    XCTAssertEqual(attribute("id", in: populatedListbox), "populated-search-listbox")
    XCTAssertEqual(attribute("role", in: populatedListbox), "listbox")
    XCTAssertEqual(attribute("aria-label", in: populatedListbox), "Search results")
    XCTAssertNil(attribute("hidden", in: populatedListbox))
  }

  // MARK: - Findings #4, #9 & #27: SearchMenuView combobox, close button & 4px grid

  func testSearchMenuEmitsComboboxListboxInnerCloseButtonAndGridSpacing() throws {
    let (root, _, css) = try capture {
      SearchMenuView(id: "site-search", placeholder: "Search title").build()
    }

    let nodes = descendants(of: root)

    let input = try XCTUnwrap(nodes.first { $0.tag == "input" && hasClass("search-input", in: $0) })
    XCTAssertEqual(attribute("role", in: input), "combobox")
    XCTAssertEqual(attribute("aria-autocomplete", in: input), "list")
    XCTAssertEqual(attribute("aria-controls", in: input), "site-search-listbox")
    XCTAssertEqual(attribute("aria-expanded", in: input), "false")

    let listbox = try XCTUnwrap(nodes.first { hasClass("typeahead-search-menu", in: $0) })
    XCTAssertEqual(attribute("id", in: listbox), "site-search-listbox")
    XCTAssertEqual(attribute("role", in: listbox), "listbox")
    XCTAssertEqual(attribute("aria-label", in: listbox), "Search results")
    XCTAssertEqual(attribute("data-open", in: listbox), "false")
    XCTAssertEqual(attribute("hidden", in: listbox), "hidden")

    let inputRow = try XCTUnwrap(nodes.first { hasClass("search-menu-input-row", in: $0) })
    let closeButton = try XCTUnwrap(
      descendants(of: inputRow).first { $0.tag == "button" && hasClass("search-menu-close", in: $0) }
    )
    XCTAssertEqual(attribute("type", in: closeButton), "button")
    XCTAssertEqual(attribute("aria-label", in: closeButton), "Close search")

    let inputRowRule = try XCTUnwrap(
      css.components(separatedBy: "}").first { $0.contains(".search-menu-input-row {") }
    )
    XCTAssertTrue(inputRowRule.contains("gap: var(--spacing-8)"), inputRowRule)

    let hintGroupRule = try XCTUnwrap(
      css.components(separatedBy: "}").first { $0.contains(".keyboard-hint-group {") }
    )
    XCTAssertTrue(hintGroupRule.contains("gap: var(--spacing-8)"), hintGroupRule)
    XCTAssertFalse(css.contains("var(--spacing-6)"), css)
  }
}
