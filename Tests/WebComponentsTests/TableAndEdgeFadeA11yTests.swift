import CSSBuilder
import DOMBuilder
import DesignTokens
import HTMLBuilder
import WebTypes
import XCTest
@testable import WebComponents

final class TableAndEdgeFadeA11yTests: XCTestCase {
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

  private func descendants(of element: DOM.Element) -> [DOM.Element] {
    var found: [DOM.Element] = [element]
    for child in element.children {
      if let childElement = child as? DOM.Element {
        found.append(contentsOf: descendants(of: childElement))
      }
    }
    return found
  }

  // MARK: - TableView separator ARIA & focus/drag CSS

  func testTableResizersEmitSeparatorAriaAtBothSelectionAndDataHeaderSites() throws {
    let columns: [TableView.Column] = [
      TableView.Column(id: "author", label: "Author", sortable: true, width: px(160)),
      TableView.Column(id: "message", label: "Message", sortable: false),
      TableView.Column(id: "status", label: "Status", sortable: true, fitsHeader: true),
    ]
    let rows: [TableView.Row] = [
      TableView.Row(
        id: "r1",
        cells: [
          "author": DOM.Text("Alice"),
          "message": DOM.Text("A long plain-text message"),
          "status": DOM.Text("Pending"),
        ]
      )
    ]

    let (root, css) = try capture {
      TableView(
        captionContent: "Audit test table",
        columns: columns,
        data: rows,
        selectionMode: .multiple
      ).build()
    }
    let all = descendants(of: root)

    // Selection column `<col>` carries `data-table-column-id="selection"` so
    // keyboard and pointer resizing can update it cleanly.
    let selectionCol = try XCTUnwrap(all.first { $0.tag == "col" && hasClass("table-col-selection", in: $0) })
    XCTAssertEqual(attribute("data-table-column-id", in: selectionCol), "selection")
    XCTAssertEqual(attribute("width", in: selectionCol), "44")

    // Site 1: Selection column header resizer.
    let selectionTh = try XCTUnwrap(all.first { hasClass("table-selection-header", in: $0) })
    let selectionResizer = try XCTUnwrap(descendants(of: selectionTh).first { hasClass("table-resizer", in: $0) })
    XCTAssertEqual(attribute("role", in: selectionResizer), "separator")
    XCTAssertEqual(attribute("aria-orientation", in: selectionResizer), "vertical")
    XCTAssertEqual(attribute("tabindex", in: selectionResizer), "0")
    XCTAssertEqual(attribute("aria-label", in: selectionResizer), "Resize selection column")
    XCTAssertEqual(attribute("aria-valuemin", in: selectionResizer), "44")
    XCTAssertEqual(attribute("aria-valuenow", in: selectionResizer), "44")
    XCTAssertEqual(attribute("aria-valuemax", in: selectionResizer), "2000")

    // Site 2: Data column header resizers.
    let columnHeaders = all.filter { hasClass("table-column-header", in: $0) }
    XCTAssertEqual(columnHeaders.count, 3)

    let authorResizer = try XCTUnwrap(descendants(of: columnHeaders[0]).first { hasClass("table-resizer", in: $0) })
    XCTAssertEqual(attribute("role", in: authorResizer), "separator")
    XCTAssertEqual(attribute("aria-orientation", in: authorResizer), "vertical")
    XCTAssertEqual(attribute("tabindex", in: authorResizer), "0")
    XCTAssertEqual(attribute("aria-label", in: authorResizer), "Resize Author column")
    XCTAssertEqual(attribute("aria-valuemin", in: authorResizer), "50")
    XCTAssertEqual(attribute("aria-valuenow", in: authorResizer), "160")

    // Flex column with no declared px width omits `aria-valuenow` at SSR time.
    let messageResizer = try XCTUnwrap(descendants(of: columnHeaders[1]).first { hasClass("table-resizer", in: $0) })
    XCTAssertEqual(attribute("role", in: messageResizer), "separator")
    XCTAssertEqual(attribute("aria-orientation", in: messageResizer), "vertical")
    XCTAssertEqual(attribute("tabindex", in: messageResizer), "0")
    XCTAssertEqual(attribute("aria-label", in: messageResizer), "Resize Message column")
    XCTAssertEqual(attribute("aria-valuemin", in: messageResizer), "50")
    XCTAssertNil(attribute("aria-valuenow", in: messageResizer))

    // `fitsHeader` column emits its computed header-floor width as initial `aria-valuenow`.
    let statusResizer = try XCTUnwrap(descendants(of: columnHeaders[2]).first { hasClass("table-resizer", in: $0) })
    XCTAssertEqual(attribute("role", in: statusResizer), "separator")
    XCTAssertEqual(attribute("aria-orientation", in: statusResizer), "vertical")
    XCTAssertEqual(attribute("tabindex", in: statusResizer), "0")
    XCTAssertEqual(attribute("aria-label", in: statusResizer), "Resize Status column")
    XCTAssertEqual(attribute("aria-valuemin", in: statusResizer), "50")
    XCTAssertEqual(attribute("aria-valuenow", in: statusResizer), "72")

    // Focus-visible indicator and `data-resizing="true"` CSS styling.
    XCTAssertTrue(css.contains(".table-resizer:focus-visible"), css)
    XCTAssertTrue(css.contains("var(--border-color-blue-focus)"), css)
    XCTAssertTrue(css.contains(".table-resizer[data-resizing='true']"), css)
    XCTAssertTrue(css.contains("touch-action: none"), css)
  }

  func testTableResizerKeyboardLogicHandlesLTRRTLShiftAndAutoFit() {
    // LTR: Right widens, Left narrows; Shift triples the step (16px -> 48px).
    XCTAssertEqual(
      TableResizerLogic.action(key: "ArrowRight", shiftKey: false, isRTL: false),
      .adjustWidth(delta: 16.0)
    )
    XCTAssertEqual(
      TableResizerLogic.action(key: "ArrowRight", shiftKey: true, isRTL: false),
      .adjustWidth(delta: 48.0)
    )
    XCTAssertEqual(
      TableResizerLogic.action(key: "ArrowLeft", shiftKey: false, isRTL: false),
      .adjustWidth(delta: -16.0)
    )
    XCTAssertEqual(
      TableResizerLogic.action(key: "ArrowLeft", shiftKey: true, isRTL: false),
      .adjustWidth(delta: -48.0)
    )

    // RTL: Left widens, Right narrows.
    XCTAssertEqual(
      TableResizerLogic.action(key: "ArrowLeft", shiftKey: false, isRTL: true),
      .adjustWidth(delta: 16.0)
    )
    XCTAssertEqual(
      TableResizerLogic.action(key: "ArrowLeft", shiftKey: true, isRTL: true),
      .adjustWidth(delta: 48.0)
    )
    XCTAssertEqual(
      TableResizerLogic.action(key: "ArrowRight", shiftKey: false, isRTL: true),
      .adjustWidth(delta: -16.0)
    )
    XCTAssertEqual(
      TableResizerLogic.action(key: "ArrowRight", shiftKey: true, isRTL: true),
      .adjustWidth(delta: -48.0)
    )

    // Enter, Space, and Home trigger auto-fit.
    XCTAssertEqual(TableResizerLogic.action(key: "Enter", shiftKey: false, isRTL: false), .autoFit)
    XCTAssertEqual(TableResizerLogic.action(key: " ", shiftKey: false, isRTL: false), .autoFit)
    XCTAssertEqual(TableResizerLogic.action(key: "Home", shiftKey: false, isRTL: false), .autoFit)

    // Modified shortcuts and unrelated keys are ignored.
    XCTAssertNil(TableResizerLogic.action(key: "ArrowLeft", shiftKey: false, metaKey: true, isRTL: false))
    XCTAssertNil(TableResizerLogic.action(key: "ArrowRight", shiftKey: false, ctrlKey: true, isRTL: false))
    XCTAssertNil(TableResizerLogic.action(key: "ArrowRight", shiftKey: false, altKey: true, isRTL: false))
    XCTAssertNil(TableResizerLogic.action(key: "Tab", shiftKey: false, isRTL: false))
    XCTAssertNil(TableResizerLogic.action(key: "Escape", shiftKey: false, isRTL: false))

    // Clamping enforces at least 50px (or column floor) and caps at 2000px.
    XCTAssertEqual(TableResizerLogic.clampedWidth(20.0, minWidth: 30.0), 50.0)
    XCTAssertEqual(TableResizerLogic.clampedWidth(60.0, minWidth: 92.0), 92.0)
    XCTAssertEqual(TableResizerLogic.clampedWidth(2600.0, minWidth: 80.0), 2000.0)
    XCTAssertEqual(TableResizerLogic.clampedWidth(220.0, minWidth: 80.0), 220.0)
  }

  // MARK: - EdgeFadeView plain-text keyboard disclosure & CSS

  func testEdgeFadeDisclosurePlanPromotesPlainOverflowingAndCleansUpWhenNotOverflowing() {
    // Plain overflowing expandable cell becomes keyboard-reachable button disclosure.
    let collapsedPlain = EdgeFadeDisclosurePlan.resolve(
      isExpandable: true,
      overflowing: true,
      expanded: false,
      hasInteractiveControl: false,
      wasKbdMarked: false,
      hadTabindex: false
    )
    XCTAssertEqual(
      collapsedPlain,
      EdgeFadeDisclosurePlan(
        isPlainExpandable: true,
        tabindex: .setZero,
        roleIsButton: true,
        ariaExpanded: .collapsed,
        kbdMarked: true
      )
    )

    // Expanded plain cell keeps disclosure semantics with `aria-expanded="true"`.
    let expandedPlain = EdgeFadeDisclosurePlan.resolve(
      isExpandable: true,
      overflowing: true,
      expanded: true,
      hasInteractiveControl: false,
      wasKbdMarked: true,
      hadTabindex: true
    )
    XCTAssertEqual(expandedPlain.ariaExpanded, .expanded)
    XCTAssertEqual(expandedPlain.tabindex, .setZero)
    XCTAssertTrue(expandedPlain.roleIsButton)
    XCTAssertTrue(expandedPlain.kbdMarked)

    // Once overflow disappears, keyboard-disclosure attributes and tab stop are removed.
    let cleanedUp = EdgeFadeDisclosurePlan.resolve(
      isExpandable: true,
      overflowing: false,
      expanded: false,
      hasInteractiveControl: false,
      wasKbdMarked: true,
      hadTabindex: true
    )
    XCTAssertEqual(
      cleanedUp,
      EdgeFadeDisclosurePlan(
        isPlainExpandable: false,
        tabindex: .remove,
        roleIsButton: false,
        ariaExpanded: .none,
        kbdMarked: false
      )
    )

    // If a previously kbd-marked cell gains a link while still overflowing,
    // remove button disclosure and restore `tabindex="-1"` (no duplicate tab stop).
    let transitionedToLink = EdgeFadeDisclosurePlan.resolve(
      isExpandable: true,
      overflowing: true,
      expanded: false,
      hasInteractiveControl: true,
      wasKbdMarked: true,
      hadTabindex: true
    )
    XCTAssertEqual(
      transitionedToLink,
      EdgeFadeDisclosurePlan(
        isPlainExpandable: false,
        tabindex: .setNegativeOne,
        roleIsButton: false,
        ariaExpanded: .none,
        kbdMarked: false
      )
    )

    // Link-bearing overflowing cell never receives `role="button"` or `tabindex="0"`.
    let linkCell = EdgeFadeDisclosurePlan.resolve(
      isExpandable: true,
      overflowing: true,
      expanded: false,
      hasInteractiveControl: true,
      wasKbdMarked: false,
      hadTabindex: false
    )
    XCTAssertEqual(
      linkCell,
      EdgeFadeDisclosurePlan(
        isPlainExpandable: false,
        tabindex: .setNegativeOne,
        roleIsButton: false,
        ariaExpanded: .none,
        kbdMarked: false
      )
    )
  }

  func testEdgeFadeCSSIncludesPlainKeyboardDisclosureFocusRing() throws {
    let (_, css) = try capture {
      div { "Example" }
        .class("edge-fade-test-box")
        .style {
          edgeFadeView("&")
        }
        .build()
    }
    XCTAssertTrue(
      css.contains("[data-edge-fade-view='expand'][data-edge-fade-kbd='true']:focus-visible"),
      css
    )
    XCTAssertTrue(css.contains("var(--border-color-blue-focus)"), css)
    // Link-bearing focus-within expansion rule remains intact.
    XCTAssertTrue(css.contains("[data-edge-fade-view='expand']:has(:focus-visible)"), css)
    // Vertical writing mode edge fade rules use vertical linear gradients.
    XCTAssertTrue(css.contains("[data-edge-fade-axis='vertical']"), css)
    XCTAssertTrue(css.contains("to bottom"), css)
    XCTAssertTrue(css.contains("to top"), css)
  }

  func testControlEdgeFadeKeysRTLOnInputDirectionAndTextControlsEmitDirAuto() throws {
    let (inputRoot, inputCSS) = try capture {
      TextInputView(id: "auto-input", name: "auto-input").build()
    }
    let inputEl = try XCTUnwrap(descendants(of: inputRoot).first { $0.tag == "input" })
    XCTAssertEqual(attribute("dir", in: inputEl), "auto")
    XCTAssertTrue(inputCSS.contains(":has(> .text-input-input:dir(rtl))"), inputCSS)

    let (emailRoot, _) = try capture {
      TextInputView(id: "email-input", name: "email", type: .email).build()
    }
    let emailEl = try XCTUnwrap(descendants(of: emailRoot).first { $0.tag == "input" })
    XCTAssertNil(attribute("dir", in: emailEl))

    let (explicitRoot, _) = try capture {
      TextInputView(id: "explicit-dir", name: "explicit", inputAttributes: [("dir", "ltr")]).build()
    }
    let explicitEl = try XCTUnwrap(descendants(of: explicitRoot).first { $0.tag == "input" })
    XCTAssertEqual(attribute("dir", in: explicitEl), "ltr")

    let (areaRoot, _) = try capture {
      TextAreaView(id: "auto-area", name: "auto-area").build()
    }
    let areaEl = try XCTUnwrap(descendants(of: areaRoot).first { $0.tag == "textarea" })
    XCTAssertEqual(attribute("dir", in: areaEl), "auto")

    let (searchRoot, _) = try capture {
      SearchBarView(searchField: "q").build()
    }
    let searchEl = try XCTUnwrap(descendants(of: searchRoot).first { $0.tag == "input" })
    XCTAssertEqual(attribute("dir", in: searchEl), "auto")
  }

  func testTableCellAndTableHeaderUseLogicalAlignmentAndMargin() throws {
    let (_, cellCSS) = try capture {
      TableCellView(.text("Value"), align: .end).build()
    }
    XCTAssertTrue(cellCSS.contains("text-align: start") || cellCSS.contains("text-align:start"), cellCSS)
    XCTAssertTrue(cellCSS.contains("text-align: end") || cellCSS.contains("text-align:end"), cellCSS)

    let (_, tableCSS) = try capture {
      TableView(
        columns: [TableView.Column(id: "c", label: "Col")],
        rows: [TableView.Row(id: "r", cells: ["c": "Val"])]
      ).build()
    }
    XCTAssertTrue(
      tableCSS.contains("margin-inline-start: 0") || tableCSS.contains("margin-inline-start:0"),
      tableCSS)
  }

  func testScrollPortAndPassageDiffAlignmentRespectRTLAndVerticalRLStartEdge() {
    // Wide element in LTR aligns its left edge; in RTL / vertical-rl aligns its right edge.
    XCTAssertEqual(
      ScrollPort.horizontalRevealDelta(left: -20, elementWidth: 500, viewportWidth: 300, startOnRight: false),
      -20, accuracy: 1e-9)
    XCTAssertEqual(
      ScrollPort.horizontalRevealDelta(left: -20, elementWidth: 500, viewportWidth: 300, startOnRight: true),
      180, accuracy: 1e-9)
    // Narrow element already inside viewport requires zero shift.
    XCTAssertEqual(
      ScrollPort.horizontalRevealDelta(left: 40, elementWidth: 100, viewportWidth: 300, startOnRight: true),
      0, accuracy: 1e-9)

    XCTAssertEqual(
      PassageDiffAlignment.gutter(codeStart: 120, boxStart: 100, borderStart: 2, rightToLeft: false),
      18, accuracy: 1e-9)
    XCTAssertEqual(
      PassageDiffAlignment.gutter(codeStart: 480, boxStart: 500, borderStart: 2, rightToLeft: true),
      18, accuracy: 1e-9)
    XCTAssertEqual(
      PassageDiffAlignment.startDelta(codeStart: 120, textStart: 112, rightToLeft: false),
      8, accuracy: 1e-9)
    XCTAssertEqual(
      PassageDiffAlignment.startDelta(codeStart: 480, textStart: 488, rightToLeft: true),
      8, accuracy: 1e-9)
  }
}
