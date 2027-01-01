import CSSBuilder
import DOMBuilder
import HTMLBuilder
import WebTypes
import XCTest
@testable import WebComponents

final class SidebarAndSheetTests: XCTestCase {
  private func capture(_ build: () -> DOM.Node) throws -> DOM.Element {
    var node: DOM.Node?
    _ = HTMLGlobalStyle.collecting { node = build() }
    return try XCTUnwrap(node as? DOM.Element)
  }

  private func attribute(_ name: String, in element: DOM.Element) -> String? {
    element.attributes.first { $0.0 == name }?.1
  }

  private func hasClass(_ className: String, in element: DOM.Element) -> Bool {
    guard let classes = attribute("class", in: element) else { return false }
    return classes.split(whereSeparator: \.isWhitespace).contains(Substring(className))
  }

  // MARK: - SidebarView default ID and collapsed inert

  func testSidebarViewEmitsStableDefaultIDAndInertOnlyWhenCollapsed() throws {
    let expanded = try capture {
      SidebarView(class: "records-sidebar") {
        p { "Navigation" }
      }.build()
    }
    XCTAssertEqual(expanded.tag, "aside")
    XCTAssertEqual(attribute("id", in: expanded), "page-sidebar")
    XCTAssertTrue(hasClass("sidebar-view", in: expanded))
    XCTAssertTrue(hasClass("records-sidebar", in: expanded))
    XCTAssertFalse(hasClass("sidebar-collapsed", in: expanded))
    XCTAssertNil(attribute("inert", in: expanded))

    let collapsed = try capture {
      SidebarView(class: "records-sidebar", collapsed: true) {
        p { "Navigation" }
      }.build()
    }
    XCTAssertEqual(collapsed.tag, "aside")
    XCTAssertEqual(attribute("id", in: collapsed), "page-sidebar")
    XCTAssertTrue(hasClass("sidebar-collapsed", in: collapsed))
    XCTAssertEqual(attribute("inert", in: collapsed), "")

    let custom = try capture {
      SidebarView(id: "custom-sidebar", class: "records-sidebar", collapsed: true) {
        p { "Navigation" }
      }.build()
    }
    XCTAssertEqual(attribute("id", in: custom), "custom-sidebar")
    XCTAssertEqual(attribute("inert", in: custom), "")

    let anonymous = try capture {
      SidebarView(id: "", class: "records-sidebar") {
        p { "Navigation" }
      }.build()
    }
    XCTAssertNil(attribute("id", in: anonymous))
    XCTAssertNil(attribute("inert", in: anonymous))
  }

  // MARK: - SheetView SSR closed inert

  func testPopoverAnchorsAreUniqueAndStayOutOfSharedStyles() {
    let first = DialogSheetAnchor.name(for: 17)
    let second = DialogSheetAnchor.name(for: 18)
    XCTAssertNotEqual(first, second)
    XCTAssertEqual(first, DialogSheetAnchor.name(for: 17))
    XCTAssertTrue(first.hasPrefix("--"))
    let sheets = HTMLGlobalStyle.collecting {
      _ = SheetView(placement: .popover) { "Popover" }.build()
      _ = DialogSheetView(class: "preview", ariaLabel: "Preview").build()
    }
    let css = sheets.currentStyleSheets().map(\.css).joined(separator: "\n")
    XCTAssertTrue(css.contains("position-area:"))
    XCTAssertTrue(css.contains("position-try-fallbacks:"))
    XCTAssertFalse(css.contains("position-anchor:"))
  }

  func testClosingOnePopoverKeepsOtherAnchorsOnTheSameOpener() {
    let first = DialogSheetAnchor.name(for: 31)
    let second = DialogSheetAnchor.name(for: 32)
    let one = DialogSheetAnchor.updating("", name: first, active: true)
    let both = DialogSheetAnchor.updating(one, name: second, active: true)
    XCTAssertEqual(both, "\(first), \(second)")
    XCTAssertEqual(DialogSheetAnchor.updating(both, name: first, active: false), second)
    XCTAssertEqual(DialogSheetAnchor.updating(both, name: second, active: false), first)
    XCTAssertEqual(DialogSheetAnchor.updating(one, name: first, active: false), "")
  }

  func testSheetViewEmitsClosedStateAriaHiddenAndInertAcrossPlacements() throws {
    let placements: [(SheetView.Placement, String)] = [
      (.belowNavbar(height: 96), "navbar"),
      (.pane, "pane"),
      (.viewport, "viewport"),
      (.popover, "popover"),
    ]
    for (placement, expectedPlacement) in placements {
      let sheet = try capture {
        SheetView(id: "sheet-\(expectedPlacement)", class: "demo-sheet", placement: placement) {
          ButtonView(label: "Action")
        }.build()
      }
      XCTAssertEqual(attribute("id", in: sheet), "sheet-\(expectedPlacement)")
      XCTAssertEqual(attribute("data-state", in: sheet), "closed")
      XCTAssertEqual(attribute("data-placement", in: sheet), expectedPlacement)
      XCTAssertEqual(attribute("aria-hidden", in: sheet), "true")
      XCTAssertEqual(attribute("inert", in: sheet), "")
    }
  }

  // MARK: - EllipsisMenuView modal Settings dialog semantics

  func testEllipsisMenuViewDeclaresModalSettingsDialogAndClosedInert() throws {
    let menu = try capture {
      EllipsisMenuView {
        ButtonView(label: "Light")
      }.build()
    }
    XCTAssertEqual(attribute("id", in: menu), "navbar-ellipsis-menu")
    XCTAssertTrue(hasClass("sheet-view", in: menu))
    XCTAssertTrue(hasClass("ellipsis-menu-view", in: menu))
    XCTAssertEqual(attribute("role", in: menu), "dialog")
    XCTAssertEqual(attribute("aria-modal", in: menu), "true")
    XCTAssertEqual(attribute("aria-label", in: menu), "Settings")
    XCTAssertEqual(attribute("data-state", in: menu), "closed")
    XCTAssertEqual(attribute("aria-hidden", in: menu), "true")
    XCTAssertEqual(attribute("inert", in: menu), "")
  }

  func testOverlaySurfacesAvoid100vwOverflowAndUseLogicalTooltipOffsets() {
    let sheets = HTMLGlobalStyle.collecting {
      _ = SheetView(placement: .popover) { "Popover" }.build()
      _ = DialogView(title: "Confirm", defaultAction: .cancel) { "Body" }.build()
      _ = DropdownView(
        id: "dd", name: "dd", label: "Lang",
        options: [.init(value: "eng", display: "English")]
      ).build()
      _ = TooltipView(tooltip: "Info", placement: .topStart) { "Trigger" }.build()
    }
    let css = sheets.currentStyleSheets().map(\.css).joined(separator: "\n")
    XCTAssertFalse(css.contains("100vw"), css)
    XCTAssertTrue(css.contains("100dvw"), css)
    XCTAssertTrue(css.contains("block-end center, block-start center, center"), css)
    XCTAssertTrue(css.contains("inset-inline-start:") && css.contains("inset-inline-end:"), css)
  }
}
