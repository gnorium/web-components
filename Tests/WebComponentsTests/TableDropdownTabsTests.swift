import CSSBuilder
import DOMBuilder
import DesignTokens
import HTMLBuilder
import WebTypes
import XCTest
@testable import WebComponents

final class TableDropdownTabsTests: XCTestCase {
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

  func testDisabledTabsCannotOwnTheTabStopOrNavigate() throws {
    for links in [false, true] {
      let (root, _) = try capture {
        TabsView(
          tabs: [
            TabView(name: "closed", disabled: true, url: links ? "/closed" : nil) {},
            TabView(name: "open", url: links ? "/open" : nil) {},
          ],
          activeTab: "closed"
        ).build()
      }
      let tabs = descendants(of: root).filter { hasClass("tab-view", in: $0) }
      let disabled = try XCTUnwrap(tabs.first)
      let enabled = try XCTUnwrap(tabs.last)
      XCTAssertEqual(attribute("data-active-tab", in: root), "open")
      XCTAssertEqual(attribute("tabindex", in: disabled), "-1")
      XCTAssertNil(attribute("href", in: disabled))
      if links {
        XCTAssertEqual(attribute("aria-disabled", in: disabled), "true")
        XCTAssertEqual(attribute("href", in: enabled), "/open")
        XCTAssertEqual(attribute("aria-current", in: enabled), "page")
      } else {
        XCTAssertNotNil(attribute("disabled", in: disabled))
        XCTAssertEqual(attribute("tabindex", in: enabled), "0")
        XCTAssertEqual(attribute("aria-selected", in: enabled), "true")
      }
    }
  }

  func testNoneditableChipsCannotBeRemovedOrAddExtraTabStops() throws {
    for separate in [false, true] {
      for (disabled, readonly) in [(false, false), (true, false), (false, true)] {
        let (root, css) = try capture {
          ChipInputView(
            id: "genres", name: "genres", chips: [.init(id: "verse", value: "Verse")],
            separateInput: separate, disabled: disabled, readonly: readonly
          ).build()
        }
        let nodes = descendants(of: root)
        let chip = try XCTUnwrap(nodes.first { hasClass("chip", in: $0) })
        let button = try XCTUnwrap(nodes.first { hasClass("chip-button", in: $0) })
        XCTAssertNil(attribute("tabindex", in: chip))
        XCTAssertEqual(attribute("disabled", in: button) != nil, disabled || readonly)
        XCTAssertTrue(css.contains(".chip-button:not(:disabled):hover"))
        XCTAssertTrue(nodes.contains { $0.tag == "input" && hasClass("text-input-input", in: $0) })
      }
    }
  }

  func testDisabledSelectDoesNotSubmitItsHiddenValue() throws {
    let (root, _) = try capture {
      SelectView(id: "status", name: "status", selectedValue: "closed", disabled: true).build()
    }
    let input = try XCTUnwrap(descendants(of: root).first { hasClass("select-hidden-input", in: $0) })
    XCTAssertNotNil(attribute("disabled", in: input))
    XCTAssertEqual(attribute("value", in: input), "closed")
  }

  func testDisabledMenuOptionHasNoNavigableLink() throws {
    let (item, _) = try capture {
      MenuItemView(id: "closed", value: "Closed", disabled: true, url: "/closed").build()
    }
    XCTAssertEqual(attribute("aria-disabled", in: item), "true")
    XCTAssertNil(attribute("href", in: item))
  }

  func testLookupKeepsInitialTextInBothChipLayouts() throws {
    for separate in [false, true] {
      let (root, _) = try capture {
        MultiselectLookupView(
          id: "genres", name: "genres", inputValue: "Verse", separateInput: separate
        ).build()
      }
      let input = try XCTUnwrap(descendants(of: root).first { hasClass("text-input-input", in: $0) })
      XCTAssertEqual(attribute("value", in: input), "Verse")
    }
  }

  func testCodeGutterAndShiftStylesAreMutuallyExclusive() throws {
    let (_, css) = try capture { DiffView(.passage(old: "old", new: "new")).build() }
    XCTAssertTrue(css.contains("[style*='--passage-shift']:not([style*='--code-start'])"))
  }

  func testTablePageSizeIsPositiveBeforeComputingPageCount() throws {
    for size in [0, -1, Int.max] {
      let (root, _) = try capture {
        TableView(
          captionContent: "Records",
          columns: [.init(id: "name", label: "Name")],
          data: [
            .init(cells: [TableView.NodePair("name", DOM.Text("A"))]),
            .init(cells: [TableView.NodePair("name", DOM.Text("B"))]),
          ],
          paginate: true, paginationSizeDefault: size
        ).build()
      }
      XCTAssertEqual(attribute("data-pagination-size", in: root), String(max(1, size)))
    }
  }

  // MARK: - AnimatedRightDownChevronView & TableView row-group disclosure

  func testAnimatedRightDownChevronRendersAriaHiddenSVG() throws {
    let (svgElement, _) = try capture {
      AnimatedRightDownChevronView(id: "sample", expanded: false, size: lineHeightSmall22).build()
    }
    XCTAssertEqual(svgElement.tag, "svg")
    XCTAssertEqual(attribute("aria-hidden", in: svgElement), "true")
    XCTAssertEqual(attribute("data-expanded", in: svgElement), "false")
  }

  func testTableRowGroupsRenderKeyboardAccessibleToggleButtonWrappingAriaHiddenChevron() throws {
    let columns: [TableView.Column] = [
      TableView.Column(id: "expand", label: "", sortable: false, width: px(40)),
      TableView.Column(id: "title", label: "Title", width: px(200)),
    ]
    let rows: [TableView.Row] = [
      TableView.Row(
        id: "g-custom",
        cells: [
          "expand": DOM.Text(""),
          "title": DOM.Text("Hamlet Q1"),
        ],
        groupID: "g-custom",
        isGroupHeader: true,
        groupToggleLabel: "Toggle history for Hamlet Q1"
      ),
      TableView.Row(
        id: "g-custom-0",
        cells: [
          "expand": DOM.Text(""),
          "title": DOM.Text("Figurant"),
        ],
        groupID: "g-custom",
        isGroupHeader: false
      ),
      TableView.Row(
        id: "g-default",
        cells: [
          "expand": "",
          "title": "Othello",
        ],
        groupID: "g-default",
        isGroupHeader: true
      ),
      TableView.Row(
        id: "g-pairs",
        cells: [
          TableView.NodePair("expand", DOM.Text("")),
          TableView.NodePair("title", DOM.Text("Macbeth")),
        ],
        groupID: "g-pairs",
        isGroupHeader: true,
        groupToggleLabel: "Toggle Macbeth group"
      ),
    ]

    let (root, css) = try capture {
      TableView(
        captionContent: "Lifetimes",
        columns: columns,
        data: rows,
        useRowGroups: true
      ).build()
    }
    let all = descendants(of: root)

    let toggles = all.filter { hasClass("table-group-toggle", in: $0) }
    XCTAssertEqual(toggles.count, 3)

    // Custom label from [String: DOM.Node] init
    XCTAssertEqual(toggles[0].tag, "button")
    XCTAssertEqual(attribute("type", in: toggles[0]), "button")
    XCTAssertEqual(attribute("aria-expanded", in: toggles[0]), "false")
    XCTAssertEqual(attribute("aria-label", in: toggles[0]), "Toggle history for Hamlet Q1")

    let firstChevron = try XCTUnwrap(
      descendants(of: toggles[0]).first { hasClass("animated-right-down-chevron-view", in: $0) }
    )
    XCTAssertEqual(firstChevron.tag, "svg")
    XCTAssertEqual(attribute("id", in: firstChevron), "table-group-g-custom-chevron")
    XCTAssertEqual(attribute("aria-hidden", in: firstChevron), "true")
    XCTAssertEqual(attribute("data-expanded", in: firstChevron), "false")

    // Default fallback label from [String: String] init when groupToggleLabel is nil
    XCTAssertEqual(toggles[1].tag, "button")
    XCTAssertEqual(attribute("type", in: toggles[1]), "button")
    XCTAssertEqual(attribute("aria-expanded", in: toggles[1]), "false")
    XCTAssertEqual(attribute("aria-label", in: toggles[1]), "Toggle group g-default")

    // Custom label from [NodePair] init
    XCTAssertEqual(toggles[2].tag, "button")
    XCTAssertEqual(attribute("aria-label", in: toggles[2]), "Toggle Macbeth group")

    // CSS includes inline-flex button reset, focus-visible ring, and excludes toggle from th > button block rule
    XCTAssertTrue(css.contains(".table-group-toggle"), css)
    XCTAssertTrue(css.contains(".table-group-toggle:focus-visible"), css)
    XCTAssertTrue(css.contains("th > button:not(.table-group-toggle)"), css)
  }

  // MARK: - Table resizer ARIA bounds

  func testTableResizerInitialBoundsInvariants() {
    let selection = TableResizerLogic.initialBounds(declaredWidth: 44, isSelection: true)
    XCTAssertEqual(selection.min, 44)
    XCTAssertEqual(selection.now, 44)
    XCTAssertEqual(selection.max, 2000)

    let selectionNil = TableResizerLogic.initialBounds(declaredWidth: nil, isSelection: true)
    XCTAssertEqual(selectionNil.min, 44)
    XCTAssertEqual(selectionNil.now, 44)
    XCTAssertEqual(selectionNil.max, 2000)

    // Narrow non-selection column (e.g. LifetimesView 40px expand column)
    let narrow = TableResizerLogic.initialBounds(declaredWidth: 40, isSelection: false)
    XCTAssertEqual(narrow.min, 40)
    XCTAssertEqual(narrow.now, 40)
    XCTAssertEqual(narrow.max, 2000)
    XCTAssertLessThanOrEqual(narrow.min, narrow.now ?? 0)
    XCTAssertLessThanOrEqual(narrow.now ?? 0, narrow.max)

    // Standard declared width
    let standard = TableResizerLogic.initialBounds(declaredWidth: 160, isSelection: false)
    XCTAssertEqual(standard.min, 50)
    XCTAssertEqual(standard.now, 160)
    XCTAssertEqual(standard.max, 2000)

    // Flex column with no declared px width
    let flex = TableResizerLogic.initialBounds(declaredWidth: nil, isSelection: false)
    XCTAssertEqual(flex.min, 50)
    XCTAssertNil(flex.now)
    XCTAssertEqual(flex.max, 2000)

    // Oversized declared width clamps to maximumWidth
    let oversized = TableResizerLogic.initialBounds(declaredWidth: 3200, isSelection: false)
    XCTAssertEqual(oversized.min, 50)
    XCTAssertEqual(oversized.now, 2000)
    XCTAssertEqual(oversized.max, 2000)

    // Zero/invalid declared width falls back cleanly to default minimum
    let zero = TableResizerLogic.initialBounds(declaredWidth: 0, isSelection: false)
    XCTAssertEqual(zero.min, 50)
    XCTAssertEqual(zero.now, 50)
    XCTAssertEqual(zero.max, 2000)

    // Clamping supports both default 50px floor and explicit narrow column floor
    XCTAssertEqual(TableResizerLogic.clampedWidth(20.0, minWidth: 30.0), 50.0)
    XCTAssertEqual(TableResizerLogic.clampedWidth(30.0, minWidth: 44.0, floor: 44.0), 44.0)
    XCTAssertEqual(TableResizerLogic.clampedWidth(30.0, minWidth: 40.0, floor: 40.0), 40.0)
  }

  func testTableResizersEmitConsistentMinNowMaxBoundsOnSelectionAndNarrowColumns() throws {
    let columns: [TableView.Column] = [
      TableView.Column(id: "expand", label: "", sortable: false, width: px(40)),
      TableView.Column(id: "author", label: "Author", sortable: true, width: px(160)),
      TableView.Column(id: "notes", label: "Notes", sortable: false),
      TableView.Column(id: "status", label: "Status", sortable: true, fitsHeader: true),
    ]
    let rows: [TableView.Row] = [
      TableView.Row(
        id: "r1",
        cells: [
          "expand": "",
          "author": "Alice",
          "notes": "Hello",
          "status": "Open",
        ]
      )
    ]

    let (root, _) = try capture {
      TableView(
        captionContent: "Bounds table",
        columns: columns,
        data: rows,
        selectionMode: .multiple
      ).build()
    }
    let all = descendants(of: root)

    // Selection column resizer: min=44, now=44, max=2000
    let selectionTh = try XCTUnwrap(all.first { hasClass("table-selection-header", in: $0) })
    let selectionResizer = try XCTUnwrap(descendants(of: selectionTh).first { hasClass("table-resizer", in: $0) })
    XCTAssertEqual(attribute("aria-valuemin", in: selectionResizer), "44")
    XCTAssertEqual(attribute("aria-valuenow", in: selectionResizer), "44")
    XCTAssertEqual(attribute("aria-valuemax", in: selectionResizer), "2000")

    let columnHeaders = all.filter { hasClass("table-column-header", in: $0) }
    XCTAssertEqual(columnHeaders.count, 4)

    // Narrow 40px expand column: min=40, now=40, max=2000 (min <= now <= max)
    let expandResizer = try XCTUnwrap(descendants(of: columnHeaders[0]).first { hasClass("table-resizer", in: $0) })
    let expandMin = try XCTUnwrap(attribute("aria-valuemin", in: expandResizer).flatMap(Int.init))
    let expandNow = try XCTUnwrap(attribute("aria-valuenow", in: expandResizer).flatMap(Int.init))
    let expandMax = try XCTUnwrap(attribute("aria-valuemax", in: expandResizer).flatMap(Int.init))
    XCTAssertEqual(expandMin, 40)
    XCTAssertEqual(expandNow, 40)
    XCTAssertEqual(expandMax, 2000)
    XCTAssertLessThanOrEqual(expandMin, expandNow)
    XCTAssertLessThanOrEqual(expandNow, expandMax)

    // Regular 160px column: min=50, now=160, max=2000
    let authorResizer = try XCTUnwrap(descendants(of: columnHeaders[1]).first { hasClass("table-resizer", in: $0) })
    XCTAssertEqual(attribute("aria-valuemin", in: authorResizer), "50")
    XCTAssertEqual(attribute("aria-valuenow", in: authorResizer), "160")
    XCTAssertEqual(attribute("aria-valuemax", in: authorResizer), "2000")

    // Flex column: min=50, now=nil (populated on client), max=2000
    let notesResizer = try XCTUnwrap(descendants(of: columnHeaders[2]).first { hasClass("table-resizer", in: $0) })
    XCTAssertEqual(attribute("aria-valuemin", in: notesResizer), "50")
    XCTAssertNil(attribute("aria-valuenow", in: notesResizer))
    XCTAssertEqual(attribute("aria-valuemax", in: notesResizer), "2000")

    // fitsHeader column: min=50, now=72, max=2000
    let statusResizer = try XCTUnwrap(descendants(of: columnHeaders[3]).first { hasClass("table-resizer", in: $0) })
    XCTAssertEqual(attribute("aria-valuemin", in: statusResizer), "50")
    XCTAssertEqual(attribute("aria-valuenow", in: statusResizer), "72")
    XCTAssertEqual(attribute("aria-valuemax", in: statusResizer), "2000")
  }

  // MARK: - Dropdown accessible name includes selected value

  func testDropdownTriggerReferencesBothLabelAndValueIDs() throws {
    let options = [
      DropdownView.DropdownOption(value: "eng", display: "English"),
      DropdownView.DropdownOption(value: "fra", display: "French"),
    ]
    let (root, _) = try capture {
      DropdownView(
        id: "lang",
        name: "language",
        label: "Language",
        options: options,
        selectedValue: "fra"
      ).build()
    }
    let all = descendants(of: root)

    let selectedText = try XCTUnwrap(all.first { hasClass("dropdown-selected-text", in: $0) })
    XCTAssertEqual(attribute("id", in: selectedText), "lang-value")

    let trigger = try XCTUnwrap(all.first { attribute("id", in: $0) == "lang-trigger" })
    XCTAssertEqual(attribute("aria-labelledby", in: trigger), "lang-label lang-value")
    XCTAssertNil(attribute("aria-activedescendant", in: trigger))

    // Listbox retains label-only naming.
    let listbox = try XCTUnwrap(all.first { hasClass("dropdown-options-list", in: $0) })
    XCTAssertEqual(attribute("aria-labelledby", in: listbox), "lang-label")
  }

  func testDropdownWithoutLabelOmitsAriaLabelledbyAndKeepsValueID() throws {
    let options = [
      DropdownView.DropdownOption(value: "a", display: "Alpha")
    ]
    let (root, _) = try capture {
      DropdownView(
        id: "unlabeled",
        name: "unlabeled",
        label: "",
        options: options,
        selectedValue: "a"
      ).build()
    }
    let all = descendants(of: root)

    let selectedText = try XCTUnwrap(all.first { hasClass("dropdown-selected-text", in: $0) })
    XCTAssertEqual(attribute("id", in: selectedText), "unlabeled-value")

    let trigger = try XCTUnwrap(all.first { attribute("id", in: $0) == "unlabeled-trigger" })
    XCTAssertNil(attribute("aria-labelledby", in: trigger))
  }

  // MARK: - TabsView URL navigation mode vs panel/button mode

  func testTabsViewURLModeRendersSemanticNavWithoutTabRolesOrEmptyPanels() throws {
    let (root, css) = try capture {
      TabsView(
        tabs: [
          TabView(name: "bibliographic", label: "Bibliographic", url: "/mission-control/lifetimes/bibliographic") {},
          TabView(name: "lexicographic", label: "Lexicographic", url: "/mission-control/lifetimes/lexicographic") {},
        ],
        activeTab: "bibliographic",
        variant: .solid,
        fullWidth: true
      ).build()
    }
    let all = descendants(of: root)

    let list = try XCTUnwrap(all.first { hasClass("tabs-list", in: $0) })
    XCTAssertEqual(list.tag, "nav")
    XCTAssertEqual(attribute("aria-label", in: list), "Tabs")
    XCTAssertNil(attribute("role", in: list))

    let links = all.filter { hasClass("tab-view", in: $0) }
    XCTAssertEqual(links.count, 2)

    XCTAssertEqual(links[0].tag, "a")
    XCTAssertEqual(attribute("href", in: links[0]), "/mission-control/lifetimes/bibliographic")
    XCTAssertEqual(attribute("aria-current", in: links[0]), "page")
    XCTAssertEqual(attribute("data-active", in: links[0]), "true")
    XCTAssertNil(attribute("role", in: links[0]))
    XCTAssertNil(attribute("aria-selected", in: links[0]))
    XCTAssertNil(attribute("tabindex", in: links[0]))

    XCTAssertEqual(links[1].tag, "a")
    XCTAssertEqual(attribute("href", in: links[1]), "/mission-control/lifetimes/lexicographic")
    XCTAssertNil(attribute("aria-current", in: links[1]))
    XCTAssertEqual(attribute("data-active", in: links[1]), "false")
    XCTAssertNil(attribute("role", in: links[1]))
    XCTAssertNil(attribute("aria-selected", in: links[1]))
    XCTAssertNil(attribute("tabindex", in: links[1]))

    // Zero tab panels or tablist/tab roles in URL navigation mode
    XCTAssertTrue(all.filter { hasClass("tab-panel", in: $0) }.isEmpty)
    XCTAssertTrue(all.filter { attribute("role", in: $0) == "tab" }.isEmpty)
    XCTAssertTrue(all.filter { attribute("role", in: $0) == "tablist" }.isEmpty)

    // CSS targets .tab-view / [data-active=...] rather than [role='tab'] / [aria-selected=...]
    XCTAssertTrue(css.contains(".tab-view[data-active='true']"), css)
    XCTAssertTrue(css.contains(".tab-view[data-active='false']"), css)
    XCTAssertFalse(css.contains("[role='tab']"), css)
    XCTAssertFalse(css.contains("[aria-selected="), css)
  }

  func testTabsViewButtonModeWithEmptyContentOmitsPanelsAndDanglingAriaControls() throws {
    let (root, _) = try capture {
      TabsView(
        tabs: [
          TabView(name: "entries", label: "Entries") {},
          TabView(name: "records", label: "Records") {},
        ],
        activeTab: "entries",
        variant: .solid,
        idPrefix: "search-menu-"
      ).build()
    }
    let all = descendants(of: root)

    let list = try XCTUnwrap(all.first { hasClass("tabs-list", in: $0) })
    XCTAssertEqual(list.tag, "div")
    XCTAssertEqual(attribute("role", in: list), "tablist")

    let buttons = all.filter { hasClass("tab-view", in: $0) }
    XCTAssertEqual(buttons.count, 2)

    XCTAssertEqual(buttons[0].tag, "button")
    XCTAssertEqual(attribute("role", in: buttons[0]), "tab")
    XCTAssertEqual(attribute("aria-selected", in: buttons[0]), "true")
    XCTAssertEqual(attribute("data-active", in: buttons[0]), "true")
    XCTAssertEqual(attribute("tabindex", in: buttons[0]), "0")
    XCTAssertNil(attribute("aria-controls", in: buttons[0]))

    XCTAssertEqual(buttons[1].tag, "button")
    XCTAssertEqual(attribute("role", in: buttons[1]), "tab")
    XCTAssertEqual(attribute("aria-selected", in: buttons[1]), "false")
    XCTAssertEqual(attribute("data-active", in: buttons[1]), "false")
    XCTAssertEqual(attribute("tabindex", in: buttons[1]), "-1")
    XCTAssertNil(attribute("aria-controls", in: buttons[1]))

    XCTAssertTrue(all.filter { hasClass("tab-panel", in: $0) }.isEmpty)
  }

  func testTabsViewButtonModeWithContentRendersMatchingAriaControlsAndTabPanels() throws {
    let (root, _) = try capture {
      TabsView(
        tabs: [
          TabView(name: "biblio", label: "Bibliographic") { p { "Biblio summary" } },
          TabView(name: "lexico", label: "Lexicographic") { p { "Lexico summary" } },
        ],
        activeTab: "lexico",
        variant: .quiet,
        idPrefix: "profile-"
      ).build()
    }
    let all = descendants(of: root)

    let list = try XCTUnwrap(all.first { hasClass("tabs-list", in: $0) })
    XCTAssertEqual(list.tag, "div")
    XCTAssertEqual(attribute("role", in: list), "tablist")

    let buttons = all.filter { hasClass("tab-view", in: $0) }
    XCTAssertEqual(buttons.count, 2)
    XCTAssertEqual(attribute("aria-controls", in: buttons[0]), "profile-panel-biblio")
    XCTAssertEqual(attribute("aria-selected", in: buttons[0]), "false")
    XCTAssertEqual(attribute("data-active", in: buttons[0]), "false")
    XCTAssertEqual(attribute("tabindex", in: buttons[0]), "-1")

    XCTAssertEqual(attribute("aria-controls", in: buttons[1]), "profile-panel-lexico")
    XCTAssertEqual(attribute("aria-selected", in: buttons[1]), "true")
    XCTAssertEqual(attribute("data-active", in: buttons[1]), "true")
    XCTAssertEqual(attribute("tabindex", in: buttons[1]), "0")

    let panels = all.filter { hasClass("tab-panel", in: $0) }
    XCTAssertEqual(panels.count, 2)

    XCTAssertEqual(panels[0].tag, "section")
    XCTAssertEqual(attribute("role", in: panels[0]), "tabpanel")
    XCTAssertEqual(attribute("id", in: panels[0]), "profile-panel-biblio")
    XCTAssertEqual(attribute("aria-labelledby", in: panels[0]), "profile-tab-biblio")
    XCTAssertEqual(attribute("hidden", in: panels[0]), "hidden")

    XCTAssertEqual(panels[1].tag, "section")
    XCTAssertEqual(attribute("role", in: panels[1]), "tabpanel")
    XCTAssertEqual(attribute("id", in: panels[1]), "profile-panel-lexico")
    XCTAssertEqual(attribute("aria-labelledby", in: panels[1]), "profile-tab-lexico")
    XCTAssertNil(attribute("hidden", in: panels[1]))
  }
}
