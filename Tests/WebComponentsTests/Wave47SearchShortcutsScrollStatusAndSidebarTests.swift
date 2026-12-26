import CSSBuilder
import DOMBuilder
import DesignTokens
import HTMLBuilder
import WebTypes
import XCTest
@testable import WebComponents

/// Wave 47 (WP-47H, Astra 6.3 Audit #47 Findings F22, F30, F31, F32):
/// Verifies configurable global search shortcuts (`/` default + Cmd/Ctrl+K +
/// persistent `localStorage["gnorium:search-shortcut"]`), desktop `"Toggle sidebar"`
/// naming, unified search reset state, and explicit polite status/error region
/// strictly outside `[role="listbox"]`.
final class Wave47SearchShortcutsScrollStatusAndSidebarTests: XCTestCase {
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

  // MARK: - F22: Search shortcut preference & shouldOpenSearch matrix

  func testSearchShortcutStorageKeyAndModeParsing() {
    XCTAssertEqual(KeyboardShortcuts.storageKey, "gnorium:search-shortcut")
    XCTAssertEqual(KeyboardShortcuts.shortcutChangeEvent, "search-shortcut-change")

    XCTAssertEqual(KeyboardShortcuts.parseSearchShortcutMode(nil), .slash)
    XCTAssertEqual(KeyboardShortcuts.parseSearchShortcutMode(""), .slash)
    XCTAssertEqual(KeyboardShortcuts.parseSearchShortcutMode("slash"), .slash)
    XCTAssertEqual(KeyboardShortcuts.parseSearchShortcutMode(" SLASH "), .slash)
    XCTAssertEqual(KeyboardShortcuts.parseSearchShortcutMode("unknown"), .slash)

    XCTAssertEqual(KeyboardShortcuts.parseSearchShortcutMode("mod-k"), .modK)
    XCTAssertEqual(KeyboardShortcuts.parseSearchShortcutMode(" MOD-K "), .modK)

    XCTAssertEqual(KeyboardShortcuts.parseSearchShortcutMode("off"), .off)
    XCTAssertEqual(KeyboardShortcuts.parseSearchShortcutMode("OFF"), .off)

    XCTAssertEqual(KeyboardShortcuts.SearchShortcutMode.slash.next, .modK)
    XCTAssertEqual(KeyboardShortcuts.SearchShortcutMode.modK.next, .off)
    XCTAssertEqual(KeyboardShortcuts.SearchShortcutMode.off.next, .slash)

    XCTAssertEqual(KeyboardShortcuts.SearchShortcutMode.slash.storageValue, "slash")
    XCTAssertEqual(KeyboardShortcuts.SearchShortcutMode.modK.storageValue, "mod-k")
    XCTAssertEqual(KeyboardShortcuts.SearchShortcutMode.off.storageValue, "off")

    XCTAssertEqual(KeyboardShortcuts.SearchShortcutMode.slash.buttonText, "Shortcut: / or ⌘K")
    XCTAssertEqual(KeyboardShortcuts.SearchShortcutMode.modK.buttonText, "Shortcut: ⌘K only")
    XCTAssertEqual(KeyboardShortcuts.SearchShortcutMode.off.buttonText, "Shortcut: Off")
  }

  func testShouldOpenSearchMatrixAcrossModesModifiersAndEditableTargets() {
    // `.slash` (default): unmodified `/` AND Cmd/Ctrl+K outside editable targets.
    XCTAssertTrue(
      KeyboardShortcuts.shouldOpenSearch(
        key: "/", metaKey: false, ctrlKey: false, altKey: false, mode: .slash, isEditable: false))
    XCTAssertTrue(
      KeyboardShortcuts.shouldOpenSearch(
        key: "k", metaKey: true, ctrlKey: false, altKey: false, mode: .slash, isEditable: false))
    XCTAssertTrue(
      KeyboardShortcuts.shouldOpenSearch(
        key: "K", metaKey: false, ctrlKey: true, altKey: false, mode: .slash, isEditable: false))
    XCTAssertFalse(
      KeyboardShortcuts.shouldOpenSearch(
        key: "/", metaKey: true, ctrlKey: false, altKey: false, mode: .slash, isEditable: false))
    XCTAssertFalse(
      KeyboardShortcuts.shouldOpenSearch(
        key: "/", metaKey: false, ctrlKey: true, altKey: false, mode: .slash, isEditable: false))
    XCTAssertFalse(
      KeyboardShortcuts.shouldOpenSearch(
        key: "/", metaKey: false, ctrlKey: false, altKey: true, mode: .slash, isEditable: false))
    XCTAssertFalse(
      KeyboardShortcuts.shouldOpenSearch(
        key: "k", metaKey: false, ctrlKey: false, altKey: false, mode: .slash, isEditable: false))
    XCTAssertFalse(
      KeyboardShortcuts.shouldOpenSearch(
        key: "k", metaKey: true, ctrlKey: false, altKey: true, mode: .slash, isEditable: false))
    XCTAssertFalse(
      KeyboardShortcuts.shouldOpenSearch(
        key: "/", metaKey: false, ctrlKey: false, altKey: false, mode: .slash, isEditable: true))
    XCTAssertFalse(
      KeyboardShortcuts.shouldOpenSearch(
        key: "k", metaKey: true, ctrlKey: false, altKey: false, mode: .slash, isEditable: true))

    // `.modK`: Cmd/Ctrl+K only; single-character `/` is disabled.
    XCTAssertFalse(
      KeyboardShortcuts.shouldOpenSearch(
        key: "/", metaKey: false, ctrlKey: false, altKey: false, mode: .modK, isEditable: false))
    XCTAssertTrue(
      KeyboardShortcuts.shouldOpenSearch(
        key: "k", metaKey: true, ctrlKey: false, altKey: false, mode: .modK, isEditable: false))
    XCTAssertTrue(
      KeyboardShortcuts.shouldOpenSearch(
        key: "K", metaKey: false, ctrlKey: true, altKey: false, mode: .modK, isEditable: false))
    XCTAssertFalse(
      KeyboardShortcuts.shouldOpenSearch(
        key: "k", metaKey: false, ctrlKey: true, altKey: true, mode: .modK, isEditable: false))
    XCTAssertFalse(
      KeyboardShortcuts.shouldOpenSearch(
        key: "k", metaKey: true, ctrlKey: false, altKey: false, mode: .modK, isEditable: true))

    // `.off`: all global search shortcuts disabled.
    XCTAssertFalse(
      KeyboardShortcuts.shouldOpenSearch(
        key: "/", metaKey: false, ctrlKey: false, altKey: false, mode: .off, isEditable: false))
    XCTAssertFalse(
      KeyboardShortcuts.shouldOpenSearch(
        key: "k", metaKey: true, ctrlKey: false, altKey: false, mode: .off, isEditable: false))
    XCTAssertFalse(
      KeyboardShortcuts.shouldOpenSearch(
        key: "K", metaKey: false, ctrlKey: true, altKey: false, mode: .off, isEditable: false))
  }

  func testSearchMenuRendersShortcutToggleInFooter() throws {
    let (root, _, css) = try capture {
      SearchMenuView(id: "global-search", placeholder: "Search title").build()
    }

    let nodes = descendants(of: root)
    let footer = try XCTUnwrap(nodes.first { hasClass("search-menu-footer", in: $0) })
    let toggle = try XCTUnwrap(
      descendants(of: footer).first {
        $0.tag == "button" && hasClass("search-menu-shortcut-toggle", in: $0)
      }
    )

    XCTAssertEqual(attribute("type", in: toggle), "button")
    XCTAssertEqual(attribute("data-shortcut-mode", in: toggle), "slash")
    XCTAssertEqual(attribute("data-weight", in: toggle), "subtle")
    XCTAssertEqual(attribute("data-size", in: toggle), "medium")
    XCTAssertEqual(
      attribute("aria-label", in: toggle),
      KeyboardShortcuts.SearchShortcutMode.slash.ariaLabel
    )
    XCTAssertTrue(toggle.render().contains("Shortcut: / or ⌘K"))

    XCTAssertTrue(css.contains(".search-menu-footer"), css)
    XCTAssertTrue(css.contains("justify-content: space-between"), css)
    XCTAssertTrue(css.contains(".search-menu-retry"), css)
    XCTAssertFalse(css.contains("var(--spacing-6)"), css)
    XCTAssertFalse(css.contains("box-shadow"), css)
  }

  // MARK: - F31: Unified search reset state

  func testTypeaheadSearchStateResetClearsQueryAndInvalidatesPreviousGeneration() {
    var state = TypeaheadSearchState()
    state.onInput("hamlet")
    let gen = state.inputGeneration
    XCTAssertTrue(
      state.acceptMenuUpdate(
        originatingQuery: "hamlet", liveQuery: "hamlet", itemCount: 3, originatingGeneration: gen))
    XCTAssertTrue(state.moveSelection(delta: 1, itemCount: 3, liveQuery: "hamlet"))
    XCTAssertEqual(state.selectedIndex, 0)

    state.reset()
    XCTAssertEqual(state.currentQuery, "")
    XCTAssertEqual(state.selectedIndex, -1)
    XCTAssertNotEqual(state.inputGeneration, gen)
    XCTAssertFalse(state.matchesResults("hamlet"))
    XCTAssertFalse(state.matchesResults(""))
    XCTAssertFalse(
      state.canSelect(index: 0, liveQuery: "", itemCount: 3, itemQuery: "hamlet", itemGeneration: gen))
  }

  func testSearchInputClearButtonReflectsInitialEmptyAndPopulatedValue() throws {
    let (emptyRoot, _, _) = try capture {
      SearchInputView(modelValue: "", clearable: true, placeholder: "Search title").build()
    }
    let emptyClear = try XCTUnwrap(
      descendants(of: emptyRoot).first { hasClass("search-input-clear-button", in: $0) }
    )
    XCTAssertNotNil(attribute("disabled", in: emptyClear))

    let (filledRoot, _, _) = try capture {
      SearchInputView(modelValue: "hamlet", clearable: true, placeholder: "Search title").build()
    }
    let filledClear = try XCTUnwrap(
      descendants(of: filledRoot).first { hasClass("search-input-clear-button", in: $0) }
    )
    XCTAssertNil(attribute("disabled", in: filledClear))
  }

  // MARK: - F32: Polite status region outside listbox & strict response parsing

  func testTypeaheadSearchEmitsPoliteStatusRegionStrictlyOutsideListbox() throws {
    let (root, _, css) = try capture {
      TypeaheadSearchView(
        id: "site-search",
        formAction: "/biblio-records",
        placeholder: "Search title"
      ).build()
    }

    let nodes = descendants(of: root)
    let listbox = try XCTUnwrap(nodes.first { hasClass("typeahead-search-menu", in: $0) })
    let status = try XCTUnwrap(nodes.first { hasClass("typeahead-search-status", in: $0) })

    XCTAssertEqual(attribute("role", in: listbox), "listbox")
    XCTAssertEqual(attribute("id", in: status), "site-search-status")
    XCTAssertEqual(attribute("role", in: status), "status")
    XCTAssertEqual(attribute("aria-live", in: status), "polite")
    XCTAssertEqual(attribute("aria-atomic", in: status), "true")
    XCTAssertEqual(attribute("data-status", in: status), "idle")

    // Status region MUST NOT be nested inside the listbox (no pseudo-options).
    let listboxDescendants = descendants(of: listbox)
    XCTAssertNil(listboxDescendants.first { hasClass("typeahead-search-status", in: $0) })
    XCTAssertNil(listboxDescendants.first { attribute("role", in: $0) == "status" })

    XCTAssertTrue(css.contains(".typeahead-search-status"), css)
    XCTAssertTrue(css.contains(".typeahead-search-status[data-status='error']"), css)
    XCTAssertTrue(css.contains(".typeahead-search-status[data-status='idle']"), css)
    XCTAssertTrue(css.contains(".typeahead-search-status[data-status='results']"), css)
  }

  func testTypeaheadSearchStatusMessagesAndDataAttributes() {
    XCTAssertEqual(TypeaheadSearchStatus.idle.dataStatus, "idle")
    XCTAssertEqual(TypeaheadSearchStatus.idle.message, "")
    XCTAssertEqual(TypeaheadSearchStatus.pending.dataStatus, "pending")
    XCTAssertEqual(TypeaheadSearchStatus.pending.message, "Searching…")
    XCTAssertEqual(TypeaheadSearchStatus.results(1).dataStatus, "results")
    XCTAssertEqual(TypeaheadSearchStatus.results(1).message, "1 result")
    XCTAssertEqual(TypeaheadSearchStatus.results(4).message, "4 results")
    XCTAssertEqual(TypeaheadSearchStatus.empty.dataStatus, "empty")
    XCTAssertEqual(TypeaheadSearchStatus.empty.message, "No matching results.")
    XCTAssertEqual(TypeaheadSearchStatus.error.dataStatus, "error")
    XCTAssertEqual(TypeaheadSearchStatus.error.message, "Search failed.")
  }

  func testSearchMenuResponseParserDistinguishesEmptyFromMalformedResponses() throws {
    let populated = """
      {"exact":[{"id":1,"text":"Hamlet","language":"English","voiceNames":"Shakespeare","class":"Play","url":"/biblio-records/eng/Hamlet/play/1","homograph":1,"color":"blue"}],"partial":[]}
      """
    let parsed = try XCTUnwrap(
      SearchMenuResponse.parse(populated, textKey: "text", subtextKey: "language")
    )
    XCTAssertEqual(parsed.count, 1)
    XCTAssertEqual(parsed[0].text, "Hamlet")
    XCTAssertEqual(parsed[0].subtext, "English")
    XCTAssertEqual(parsed[0].color, "blue")

    let emptyObject = try XCTUnwrap(
      SearchMenuResponse.parse(#"{"exact":[],"partial":[]}"#, textKey: "text", subtextKey: "language")
    )
    XCTAssertTrue(emptyObject.isEmpty)

    let emptyArray = try XCTUnwrap(
      SearchMenuResponse.parse("[]", textKey: "text", subtextKey: "language")
    )
    XCTAssertTrue(emptyArray.isEmpty)

    // Failed / unparseable payloads MUST return nil (error state), never [].
    XCTAssertNil(SearchMenuResponse.parse("", textKey: "text", subtextKey: "language"))
    XCTAssertNil(SearchMenuResponse.parse("<html>502 Bad Gateway</html>", textKey: "text", subtextKey: "language"))
    XCTAssertNil(SearchMenuResponse.parse("{malformed", textKey: "text", subtextKey: "language"))
    XCTAssertNil(SearchMenuResponse.parse(#"{"error":"unavailable"}"#, textKey: "text", subtextKey: "language"))
    XCTAssertNil(SearchMenuResponse.parse(#"{"exact":"not-an-array"}"#, textKey: "text", subtextKey: "language"))
  }

  // MARK: - F30: SidebarMenuButtonView initial & desktop/mobile naming

  func testSidebarMenuButtonEmitsExpectedInitialAttributesAndDesktopLabelMapping() throws {
    let (root, _, _) = try capture {
      SidebarMenuButtonView(show: true, weight: .quiet).build()
    }

    let button = try XCTUnwrap(
      descendants(of: root).first { $0.tag == "button" && hasClass("sidebar-menu-btn", in: $0) }
    )
    XCTAssertEqual(attribute("aria-label", in: button), "Open menu")
    XCTAssertEqual(attribute("aria-expanded", in: button), "false")
    XCTAssertEqual(attribute("aria-controls", in: button), "navbar-slide-menu")

    XCTAssertEqual(SidebarMenuButtonControl.ariaLabel(isDesktop: true), "Toggle sidebar")
    XCTAssertEqual(SidebarMenuButtonControl.ariaLabel(isDesktop: false), "Open menu")

    XCTAssertTrue(
      SidebarMenuButtonControl.ariaExpanded(isDesktop: true, sidebarCollapsed: false, slideMenuOpen: false))
    XCTAssertFalse(
      SidebarMenuButtonControl.ariaExpanded(isDesktop: true, sidebarCollapsed: true, slideMenuOpen: true))
    XCTAssertTrue(
      SidebarMenuButtonControl.ariaExpanded(isDesktop: false, sidebarCollapsed: true, slideMenuOpen: true))
    XCTAssertFalse(
      SidebarMenuButtonControl.ariaExpanded(isDesktop: false, sidebarCollapsed: false, slideMenuOpen: false))
  }
}
