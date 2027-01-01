import CSSBuilder
import DOMBuilder
import DesignTokens
import Foundation
import HTMLBuilder
import WebTypes
import XCTest
@testable import WebComponents

final class PopoverFormAndOverlayHydrationTests: XCTestCase {
  private func capture(_ build: () -> DOM.Node) throws -> (DOM.Element, String) {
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

  private func source(_ name: String) throws -> String {
    let url = URL(fileURLWithPath: #filePath)
      .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
      .appendingPathComponent("Sources/WebComponents/\(name).swift")
    return try String(contentsOf: url, encoding: .utf8)
  }

  // MARK: - SearchInputView standalone vs embedded form serialization

  func testEmbeddedSearchInputOmitsNameWhileStandaloneKeepsSearchName() throws {
    let (standaloneRoot, _) = try capture {
      SearchInputView(placeholder: "Search", standalone: true).build()
    }
    let standaloneInput = try XCTUnwrap(
      descendants(of: standaloneRoot).first { $0.tag == "input" && hasClass("search-input", in: $0) }
    )
    XCTAssertEqual(attribute("name", in: standaloneInput), "search")

    let (embeddedRoot, _) = try capture {
      SearchInputView(placeholder: "Search", standalone: false).build()
    }
    let embeddedInput = try XCTUnwrap(
      descendants(of: embeddedRoot).first { $0.tag == "input" && hasClass("search-input", in: $0) }
    )
    XCTAssertNil(attribute("name", in: embeddedInput))

    let (dropdownRoot, _) = try capture {
      DropdownView(
        id: "status",
        name: "status",
        label: "Status",
        options: [.init(value: "open", display: "Open")]
      ).build()
    }
    let dropdownSearch = try XCTUnwrap(
      descendants(of: dropdownRoot).first { $0.tag == "input" && hasClass("search-input", in: $0) }
    )
    XCTAssertNil(attribute("name", in: dropdownSearch))
  }

  // MARK: - PopoverView.Geometry flipping, clamping, and RTL

  func testPopoverGeometryFlipsAboveWhenNearBottomAndClampsBothAxes() {
    // Near bottom of viewport: bottom-start flips to top-start above anchor.
    let flipped = PopoverView.Geometry.compute(
      preferred: .bottomStart,
      anchor: .init(left: 100, top: 520, right: 340, bottom: 568),
      popoverWidth: 240,
      popoverHeight: 300,
      viewportWidth: 1000,
      viewportHeight: 600,
      gap: 4,
      margin: 8,
      isRTL: false,
      matchAnchorWidth: true
    )
    XCTAssertEqual(flipped.placement, .topStart)
    XCTAssertEqual(flipped.left, 100, accuracy: 0.001)
    XCTAssertEqual(flipped.top, 216, accuracy: 0.001)
    XCTAssertEqual(flipped.width ?? 0, 240, accuracy: 0.001)

    // RTL bottom-start aligns popover's right edge with anchor's right edge.
    let rtl = PopoverView.Geometry.compute(
      preferred: .bottomStart,
      anchor: .init(left: 500, top: 100, right: 700, bottom: 148),
      popoverWidth: 260,
      popoverHeight: 200,
      viewportWidth: 1000,
      viewportHeight: 800,
      gap: 8,
      margin: 8,
      isRTL: true,
      matchAnchorWidth: false
    )
    XCTAssertEqual(rtl.placement, .bottomStart)
    XCTAssertEqual(rtl.left, 440, accuracy: 0.001)
    XCTAssertEqual(rtl.top, 156, accuracy: 0.001)

    // Clamps inside both horizontal and vertical viewport margins.
    let clamped = PopoverView.Geometry.compute(
      preferred: .bottomStart,
      anchor: .init(left: 900, top: 760, right: 980, bottom: 790),
      popoverWidth: 300,
      popoverHeight: 250,
      viewportWidth: 1000,
      viewportHeight: 800,
      gap: 4,
      margin: 8,
      isRTL: false,
      matchAnchorWidth: false
    )
    XCTAssertEqual(clamped.placement, .topStart)
    XCTAssertEqual(clamped.left, 692, accuracy: 0.001)
    XCTAssertGreaterThanOrEqual(clamped.top, 8)
    XCTAssertLessThanOrEqual(clamped.top + 250, 792)
  }

  func testPopoverAndPickerCSSSupportAnchoredTopLayerMode() throws {
    let (_, popoverCSS) = try capture {
      PopoverView(id: "sample-pop", title: "Sample", body: { p { "Hello" } }).build()
    }
    XCTAssertTrue(popoverCSS.contains(".popover-view[popover]"), popoverCSS)
    XCTAssertTrue(popoverCSS.contains(".popover-view[data-popover-anchored='true']"), popoverCSS)

    let (_, dateCSS) = try capture {
      DatePickerView(id: "dp", name: "dp").build()
    }
    XCTAssertTrue(dateCSS.contains(".date-picker-popover:not([data-popover-anchored='true'])"), dateCSS)

    let (_, timeCSS) = try capture {
      TimeInputView(id: "ti", name: "ti").build()
    }
    XCTAssertTrue(timeCSS.contains(".time-input-popover:not([data-popover-anchored='true'])"), timeCSS)
  }

  // MARK: - Explicit empty SelectView option markup

  func testSelectViewSupportsExplicitEmptyOptionAndDefaultLabelAttribute() throws {
    let (root, _) = try capture {
      SelectView(
        id: "status-select",
        name: "status",
        menuItems: [
          .init(value: "", label: "None"),
          .init(value: "active", label: "Active"),
        ],
        selectedValue: "active",
        defaultLabel: "Select status"
      ).build()
    }
    let handle = try XCTUnwrap(descendants(of: root).first { hasClass("select-handle", in: $0) })
    XCTAssertEqual(attribute("data-default-label", in: handle), "Select status")
    let items = descendants(of: root).filter { hasClass("menu-item-view", in: $0) }
    XCTAssertEqual(items.count, 2)
    XCTAssertEqual(attribute("data-value", in: items[0]), "")
  }

  // MARK: - Client hydration wiring invariants

  func testClientHydrationContractsForMorphsValidationPortalsFocusAndTouch() throws {
    // Table live morph reconciliation
    let tableSource = try source("TableView")
    XCTAssertTrue(tableSource.contains("func reconcile()"))
    XCTAssertTrue(tableSource.contains("existing.reconcile()"))
    XCTAssertTrue(tableSource.contains("private var expandedGroups: [String] = []"))

    // Remote dropdown detached results recovery
    let dropdownSource = try source("DropdownView")
    XCTAssertTrue(dropdownSource.contains("private func isResultsListAttached() -> Bool"))
    XCTAssertTrue(dropdownSource.contains("private func releaseDetachedResultsList() -> Bool"))
    XCTAssertTrue(dropdownSource.contains("form.requestSubmit()"))
    XCTAssertFalse(dropdownSource.contains("form.submit()"))

    // Delegated bubbling menu item events and menu reconciliation
    let menuItemSource = try source("MenuItemView")
    XCTAssertTrue(menuItemSource.contains(#"guard self.menuItem.hasAttribute("data-value") else { return }"#))
    XCTAssertTrue(menuItemSource.contains(#"CustomEvent(type: "menu-item-change", detail: value, bubbles: true)"#))
    XCTAssertTrue(menuItemSource.contains(#"CustomEvent(type: "menu-item-highlight", detail: "", bubbles: true)"#))

    let menuSource = try source("MenuView")
    XCTAssertTrue(menuSource.contains("func reconcile()"))
    XCTAssertTrue(menuSource.contains(#"menu.addEventListener("menu-item-change")"#))
    XCTAssertTrue(menuSource.contains(#"menu.addEventListener("menu-item-highlight")"#))

    // Select uses requestSubmit and matches explicit empty data-value
    let selectSource = try source("SelectView")
    XCTAssertTrue(selectSource.contains("form.requestSubmit()"))
    XCTAssertFalse(selectSource.contains("form.submit()"))
    XCTAssertTrue(selectSource.contains(#"item.hasAttribute("data-value")"#))

    // FragmentHost respects defaultPrevented and nearest host
    let fragmentSource = try source("FragmentHostView")
    XCTAssertTrue(fragmentSource.contains("!event.defaultPrevented"))
    XCTAssertTrue(fragmentSource.contains(#"form.closest("[data-fragment-host-view]")?.id == host.id"#))

    // DialogSheet & Tooltip shared modal portal container + touch activation on enabled controls
    let sheetSource = try source("DialogSheetView")
    XCTAssertTrue(sheetSource.contains("static func activeModalContainer(for element: DOM.Element)"))
    XCTAssertTrue(sheetSource.contains("TooltipHydration.syncPortals(in: sheet)"))

    let tooltipSource = try source("TooltipView")
    XCTAssertTrue(tooltipSource.contains("DialogSheet.activeModalContainer(for: trigger)"))
    XCTAssertTrue(tooltipSource.contains("DialogSheet.releaseInert(on: host)"))
    XCTAssertTrue(tooltipSource.contains("if Self.enabledDescendantControl(in: self.trigger) != nil"))

    // DatePicker paging focus recovery
    let datePickerSource = try source("DatePickerView")
    XCTAssertTrue(datePickerSource.contains("activeWasNavigation && (controlBecameUnfocusable || focusLeftPopover)"))
    XCTAssertTrue(datePickerSource.contains("focusActive(visible: true)"))
  }
}
