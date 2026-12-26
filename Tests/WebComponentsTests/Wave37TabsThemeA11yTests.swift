import CSSBuilder
import DOMBuilder
import DesignTokens
import Foundation
import HTMLBuilder
import WebTypes
import XCTest
@testable import WebComponents

/// Wave 37 (WP-37C — Findings #3, #14, #15 remaining):
/// Verifies high-contrast inset focus rings on selected solid tabs (zero
/// box-shadow), SearchMenuView category tab-to-tabpanel ARIA linkage without
/// extra focus stops, and `aria-pressed` semantics on theme preference button
/// groups while leaving standard action ButtonGroupViews clean.
final class Wave37TabsThemeA11yTests: XCTestCase {
  private func capture(_ build: () -> DOM.Node) throws -> (root: DOM.Element, css: String) {
    var node: DOM.Node?
    let sheets = HTMLGlobalStyle.collecting { node = build() }.currentStyleSheets()
    return (try XCTUnwrap(node as? DOM.Element), sheets.map(\.css).joined(separator: "\n"))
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

  // MARK: - Group 1 (Finding #3): Selected solid tab inset focus ring & blue normal focus

  func testSolidTabsEmitHighContrastInsetFocusRingWithoutBoxShadow() throws {
    let (_, css) = try capture {
      TabsView(
        tabs: [
          TabView(name: "biblio", label: "Biblio-records") {},
          TabView(name: "lexico", label: "Lexico-records") {},
        ],
        activeTab: "biblio",
        variant: .solid
      ).build()
    }

    let rules = css.components(separatedBy: "}")

    let selectedSolidFocusRule = try XCTUnwrap(
      rules.first {
        $0.contains(".tabs-view.tabs-solid .tab-view[data-active='true']:focus-visible {")
      },
      css
    )
    XCTAssertTrue(
      selectedSolidFocusRule.contains("outline: var(--border-width-thick) solid var(--color-on-solid)"),
      selectedSolidFocusRule
    )
    XCTAssertTrue(
      selectedSolidFocusRule.contains("outline-offset: -4px"),
      selectedSolidFocusRule
    )

    let normalFocusRule = try XCTUnwrap(
      rules.first { $0.contains(".tabs-view .tab-view:focus-visible {") },
      css
    )
    XCTAssertTrue(
      normalFocusRule.contains("outline: var(--border-width-thick) solid var(--border-color-blue-focus)"),
      normalFocusRule
    )
    XCTAssertTrue(normalFocusRule.contains("outline-offset: -2px"), normalFocusRule)

    let pointerActiveRule = try XCTUnwrap(
      rules.first { $0.contains(".tabs-view.tabs-solid .tab-view:active:not(:focus-visible) {") },
      css
    )
    XCTAssertTrue(pointerActiveRule.contains("outline: none"), pointerActiveRule)

    XCTAssertFalse(css.contains("box-shadow"), css)
  }

  func testTabsViewControlsIDAppliesOnlyToPanelLessButtonTabs() throws {
    let (panelLessRoot, _) = try capture {
      TabsView(
        tabs: [
          TabView(name: "one", label: "One") {},
          TabView(name: "two", label: "Two") {},
        ],
        activeTab: "one",
        variant: .solid,
        controlsID: "shared-panel"
      ).build()
    }
    let panelLessNodes = descendants(of: panelLessRoot)
    let panelLessTabs = panelLessNodes.filter { attribute("role", in: $0) == "tab" }
    XCTAssertEqual(panelLessTabs.count, 2)
    for tab in panelLessTabs {
      XCTAssertEqual(attribute("aria-controls", in: tab), "shared-panel")
    }
    XCTAssertTrue(panelLessNodes.filter { hasClass("tab-panel", in: $0) }.isEmpty)

    let (withPanelsRoot, _) = try capture {
      TabsView(
        tabs: [
          TabView(name: "alpha", label: "Alpha") { p { "Alpha content" } },
          TabView(name: "beta", label: "Beta") { p { "Beta content" } },
        ],
        activeTab: "alpha",
        controlsID: "ignored-shared-panel"
      ).build()
    }
    let withPanelsTabs = descendants(of: withPanelsRoot).filter { attribute("role", in: $0) == "tab" }
    XCTAssertEqual(withPanelsTabs.count, 2)
    XCTAssertEqual(attribute("aria-controls", in: withPanelsTabs[0]), "panel-alpha")
    XCTAssertEqual(attribute("aria-controls", in: withPanelsTabs[1]), "panel-beta")

    let (navRoot, _) = try capture {
      TabsView(
        tabs: [
          TabView(name: "biblio", label: "Bibliographic", url: "/records/biblio") {},
          TabView(name: "lexico", label: "Lexicographic", url: "/records/lexico") {},
        ],
        activeTab: "biblio",
        variant: .solid,
        controlsID: "ignored-nav-panel"
      ).build()
    }
    let navLinks = descendants(of: navRoot).filter { hasClass("tab-view", in: $0) }
    XCTAssertEqual(navLinks.count, 2)
    for link in navLinks {
      XCTAssertEqual(link.tag, "a")
      XCTAssertNil(attribute("aria-controls", in: link))
    }
  }

  // MARK: - Group 2 (Finding #15 remaining): SearchMenuView category tabs & shared tabpanel

  func testSearchMenuCategoryTabsConnectToSharedSearchTabpanelWithoutTabindex() throws {
    let (root, _) = try capture {
      SearchMenuView(
        id: "site-search",
        placeholder: "Search title",
        tabs: [
          .init(
            name: "biblio-records", label: "Biblio-records",
            searchEndpoint: "/biblio-records/search", searchField: "title",
            resultUrlBase: "/biblio-records",
            resultTextKey: "text", resultSubtextKey: "language"
          ),
          .init(
            name: "lexico-records", label: "Lexico-records",
            searchEndpoint: "/lexico-records/search", searchField: "title",
            resultUrlBase: "/lexico-records",
            resultTextKey: "text", resultSubtextKey: "language"
          ),
        ]
      ).build()
    }
    let nodes = descendants(of: root)

    let tablist = try XCTUnwrap(nodes.first { attribute("role", in: $0) == "tablist" })
    let tabs = descendants(of: tablist).filter { attribute("role", in: $0) == "tab" }
    XCTAssertEqual(tabs.count, 2)
    XCTAssertEqual(attribute("id", in: tabs[0]), "search-menu-tab-biblio-records")
    XCTAssertEqual(attribute("aria-selected", in: tabs[0]), "true")
    XCTAssertEqual(attribute("aria-controls", in: tabs[0]), "site-search-panel")

    XCTAssertEqual(attribute("id", in: tabs[1]), "search-menu-tab-lexico-records")
    XCTAssertEqual(attribute("aria-selected", in: tabs[1]), "false")
    XCTAssertEqual(attribute("aria-controls", in: tabs[1]), "site-search-panel")

    // Zero empty .tab-panel nodes are generated.
    XCTAssertTrue(nodes.filter { hasClass("tab-panel", in: $0) }.isEmpty)

    // The shared search input row serves as the single tabpanel without a redundant tab stop.
    let inputRow = try XCTUnwrap(nodes.first { hasClass("search-menu-input-row", in: $0) })
    XCTAssertEqual(attribute("id", in: inputRow), "site-search-panel")
    XCTAssertEqual(attribute("role", in: inputRow), "tabpanel")
    XCTAssertEqual(attribute("aria-labelledby", in: inputRow), "search-menu-tab-biblio-records")
    XCTAssertNil(attribute("tabindex", in: inputRow))
  }

  func testSearchMenuWithoutTabsOmitsTabpanelAttributesOnInputRow() throws {
    let (root, _) = try capture {
      SearchMenuView(id: "plain-search", placeholder: "Search title").build()
    }
    let nodes = descendants(of: root)
    let inputRow = try XCTUnwrap(nodes.first { hasClass("search-menu-input-row", in: $0) })
    XCTAssertNil(attribute("id", in: inputRow))
    XCTAssertNil(attribute("role", in: inputRow))
    XCTAssertNil(attribute("aria-labelledby", in: inputRow))
    XCTAssertNil(attribute("tabindex", in: inputRow))
  }

  // MARK: - Group 3 (Finding #14): Theme preference buttons expose aria-pressed

  func testColorSchemeAndContrastButtonGroupsExposeInitialAriaPressedFalse() throws {
    let (schemeRoot, _) = try capture {
      ColorSchemeButtonGroupView(size: .large).build()
    }
    XCTAssertEqual(attribute("role", in: schemeRoot), "group")
    XCTAssertEqual(attribute("aria-label", in: schemeRoot), "Color scheme")

    let schemeButtons = descendants(of: schemeRoot).filter { hasClass("button-group-button", in: $0) }
    XCTAssertEqual(schemeButtons.count, 2)
    XCTAssertEqual(attribute("data-value", in: schemeButtons[0]), "light")
    XCTAssertEqual(attribute("aria-pressed", in: schemeButtons[0]), "false")
    XCTAssertEqual(attribute("data-value", in: schemeButtons[1]), "dark")
    XCTAssertEqual(attribute("aria-pressed", in: schemeButtons[1]), "false")

    let (contrastRoot, _) = try capture {
      ContrastButtonGroupView(size: .large).build()
    }
    XCTAssertEqual(attribute("role", in: contrastRoot), "group")
    XCTAssertEqual(attribute("aria-label", in: contrastRoot), "Contrast")

    let contrastButtons = descendants(of: contrastRoot).filter { hasClass("button-group-button", in: $0) }
    XCTAssertEqual(contrastButtons.count, 2)
    XCTAssertEqual(attribute("data-value", in: contrastButtons[0]), "standard")
    XCTAssertEqual(attribute("aria-pressed", in: contrastButtons[0]), "false")
    XCTAssertEqual(attribute("data-value", in: contrastButtons[1]), "increased")
    XCTAssertEqual(attribute("aria-pressed", in: contrastButtons[1]), "false")
  }

  func testStandardActionButtonGroupOmitsAriaPressedUnlessExplicitlyConfigured() throws {
    let (actionRoot, _) = try capture {
      ButtonGroupView(
        buttons: [
          .init(value: "save", label: "Save"),
          .init(value: "cancel", label: "Cancel"),
        ],
        ariaLabel: "Actions"
      ).build()
    }
    let actionButtons = descendants(of: actionRoot).filter { hasClass("button-group-button", in: $0) }
    XCTAssertEqual(actionButtons.count, 2)
    for button in actionButtons {
      XCTAssertNil(attribute("aria-pressed", in: button))
    }

    let (toggleRoot, _) = try capture {
      ButtonGroupView(
        buttons: [
          .init(value: "on", label: "On", ariaPressed: true),
          .init(value: "off", label: "Off", ariaPressed: false),
        ],
        ariaLabel: "Toggle"
      ).build()
    }
    let toggleButtons = descendants(of: toggleRoot).filter { hasClass("button-group-button", in: $0) }
    XCTAssertEqual(toggleButtons.count, 2)
    XCTAssertEqual(attribute("aria-pressed", in: toggleButtons[0]), "true")
    XCTAssertEqual(attribute("aria-pressed", in: toggleButtons[1]), "false")
  }
}
