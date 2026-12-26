import CSSBuilder
import DOMBuilder
import DesignTokens
import HTMLBuilder
import WebTypes
import XCTest
@testable import WebComponents

/// Wave 47 WP-47D unit tests covering:
/// - F01: Exclusive `[data-pager-kind='table-client']` ownership in `TableView` and
///   single-page reload guard in `PaginationView`
/// - F21: `TableView.Row.selectionLabel`, auto-derived first-column fallback, and `data-row-label`
/// - F34: `@media (pointer: coarse)` expanded hit area on `.table-resizer`
/// - F35: Component-owned cell/header overflow rules preserving flex `.table-sort-button`
///   and `.table-selection-container`
/// - F36: Equal/higher-specificity cell alignment rules (`data-align='number'|'end'|'center'`)
///   plus header button/label alignment
/// - F39: Persistent server pagination footer contract at 0 rows and 1 page
final class Wave47TablePagerSpecificityAndIdentityTests: XCTestCase {
  private func capture(_ build: () -> DOM.Node) throws -> (DOM.Element, String) {
    var node: DOM.Node?
    let sheets = HTMLGlobalStyle.collecting { node = build() }.currentStyleSheets()
    return (try XCTUnwrap(node as? DOM.Element), sheets.map(\.css).joined(separator: "\n"))
  }

  private func attribute(_ name: String, in element: DOM.Element) -> String? {
    element.attributes.first { $0.0 == name }?.1
  }

  private func attributes(_ name: String, in element: DOM.Element) -> [String] {
    element.attributes.filter { $0.0 == name }.map(\.1)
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

  private func plainText(of node: DOM.Node) -> String {
    if let text = node as? DOM.Text { return text.content }
    guard let element = node as? DOM.Element else { return "" }
    return element.children.map { plainText(of: $0) }.joined()
  }

  private func compactCSS(_ css: String) -> String {
    css
      .replacingOccurrences(of: "\n", with: " ")
      .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
      .replacingOccurrences(of: ": ", with: ":")
      .replacingOccurrences(of: "; ", with: ";")
      .replacingOccurrences(of: " {", with: "{")
      .replacingOccurrences(of: "{ ", with: "{")
      .replacingOccurrences(of: " }", with: "}")
  }

  // MARK: - F01: Exclusive table-client pager ownership & single-page navigation guard

  func testClientServerAndExternalFooterPagerOwnershipMarkers() throws {
    let cols = [TableView.Column(id: "name", label: "Name")]
    let rows = [
      TableView.Row(id: "1", cells: ["name": "Alice"]),
      TableView.Row(id: "2", cells: ["name": "Bob"]),
    ]

    // 1. Client-paginated table stamps data-pager-kind="table-client".
    let (clientRoot, _) = try capture {
      TableView(
        captionContent: "Client table",
        columns: cols,
        data: rows,
        paginate: true,
        paginationSizeDefault: 1
      ).build()
    }
    XCTAssertEqual(attribute("data-paginate", in: clientRoot), "true")
    XCTAssertEqual(attribute("data-paginate-server", in: clientRoot), "false")
    let clientPager = try XCTUnwrap(
      descendants(of: clientRoot).first { hasClass("pagination-view", in: $0) }
    )
    XCTAssertEqual(attribute("data-pager-kind", in: clientPager), "table-client")

    // 2. Server-paginated table stamps data-pager-kind="".
    let query = TableView.ServerQuery(path: "/biblio-records")
    let (serverRoot, _) = try capture {
      TableView(
        captionContent: "Server table",
        columns: cols,
        data: rows,
        paginate: true,
        paginationSizeDefault: 100,
        totalItems: 250,
        totalPages: 3,
        currentPage: 1,
        serverQuery: query
      ).build()
    }
    XCTAssertEqual(attribute("data-paginate", in: serverRoot), "true")
    XCTAssertEqual(attribute("data-paginate-server", in: serverRoot), "true")
    let serverPager = try XCTUnwrap(
      descendants(of: serverRoot).first { hasClass("pagination-view", in: $0) }
    )
    XCTAssertEqual(attribute("data-pager-kind", in: serverPager), "")

    // 3. External custom .table-footer pager (e.g. UsersView .users-pagination)
    // is NOT marked "table-client" and table has data-paginate="false".
    let (externalRoot, _) = try capture {
      TableView(
        captionContent: "Users",
        columns: cols,
        data: rows,
        paginate: false,
        footer: {
          PaginationView(
            currentPage: 1,
            totalPages: 3,
            previousUrl: nil,
            nextUrl: "/admin-console/users?page=2",
            class: "users-pagination"
          )
        }
      ).build()
    }
    XCTAssertEqual(attribute("data-paginate", in: externalRoot), "false")
    XCTAssertEqual(attribute("data-paginate-server", in: externalRoot), "false")
    let externalPager = try XCTUnwrap(
      descendants(of: externalRoot).first { hasClass("users-pagination", in: $0) }
    )
    XCTAssertEqual(attribute("data-pager-kind", in: externalPager), "")
  }

  func testTableOwnsClientPagerDecisionMatrix() {
    // Owned: client-paginated table + table-client kind + matching nearest table ID.
    XCTAssertTrue(
      TableView.ownsClientPager(
        tablePaginates: true,
        tableIsServerPaginated: false,
        pagerKind: "table-client",
        closestTableID: 42,
        owningTableID: 42
      )
    )

    // Rejected: non-paginated table with external footer (UsersView pattern).
    XCTAssertFalse(
      TableView.ownsClientPager(
        tablePaginates: false,
        tableIsServerPaginated: false,
        pagerKind: "",
        closestTableID: 42,
        owningTableID: 42
      )
    )
    XCTAssertFalse(
      TableView.ownsClientPager(
        tablePaginates: false,
        tableIsServerPaginated: false,
        pagerKind: "table-client",
        closestTableID: 42,
        owningTableID: 42
      )
    )

    // Rejected: server-paginated table.
    XCTAssertFalse(
      TableView.ownsClientPager(
        tablePaginates: true,
        tableIsServerPaginated: true,
        pagerKind: "table-client",
        closestTableID: 42,
        owningTableID: 42
      )
    )

    // Rejected: non-table-client pager kind (URL pager or host-owned pager).
    XCTAssertFalse(
      TableView.ownsClientPager(
        tablePaginates: true,
        tableIsServerPaginated: false,
        pagerKind: "",
        closestTableID: 42,
        owningTableID: 42
      )
    )
    XCTAssertFalse(
      TableView.ownsClientPager(
        tablePaginates: true,
        tableIsServerPaginated: false,
        pagerKind: "artifact",
        closestTableID: 42,
        owningTableID: 42
      )
    )

    // Rejected: pager belongs to a nested inner table or has no enclosing table.
    XCTAssertFalse(
      TableView.ownsClientPager(
        tablePaginates: true,
        tableIsServerPaginated: false,
        pagerKind: "table-client",
        closestTableID: 99,
        owningTableID: 42
      )
    )
    XCTAssertFalse(
      TableView.ownsClientPager(
        tablePaginates: true,
        tableIsServerPaginated: false,
        pagerKind: "table-client",
        closestTableID: nil,
        owningTableID: 42
      )
    )
  }

  func testPaginationViewSkipsRedundantReloadOnSinglePageIndex() {
    XCTAssertFalse(PaginationView.shouldNavigate(toPage: "1", currentIndex: "1", totalCount: "1"))
    XCTAssertFalse(PaginationView.shouldNavigate(toPage: "", currentIndex: "1", totalCount: "3"))
    XCTAssertTrue(PaginationView.shouldNavigate(toPage: "2", currentIndex: "1", totalCount: "3"))
    XCTAssertTrue(PaginationView.shouldNavigate(toPage: "1", currentIndex: "2", totalCount: "3"))
    XCTAssertTrue(PaginationView.shouldNavigate(toPage: "1", currentIndex: "1", totalCount: "3"))
  }

  // MARK: - F21: Row accessible selection identity & data-row-label (Contract 5)

  func testRowSelectionLabelsAndDataRowLabelCoverExplicitAutoFallbackAndCustomOverride() throws {
    let columns = [
      TableView.Column(id: "user", label: "User"),
      TableView.Column(id: "role", label: "Role"),
    ]
    let rows: [TableView.Row] = [
      // 1. Explicit selectionLabel + caller-supplied dataAttributes("row-label", ...)
      TableView.Row(
        id: "u1",
        cells: ["user": "Jane Doe", "role": "Admin"],
        dataAttributes: [TableView.AttributePair("row-label", "jane_handle")],
        selectionLabel: "Select user Jane"
      ),
      // 2. Default nil selectionLabel -> auto-derived from first column plain text (rich DOM node)
      TableView.Row(
        id: "u2",
        cells: [
          "user": TableView.compact(DOM.Text("Alice Smith"), "AS"),
          "role": DOM.Text("Envoy"),
        ]
      ),
      // 3. Empty first cell, non-empty rowID -> "Select row 123" and data-row-label="123"
      TableView.Row(
        id: "123",
        cells: [
          TableView.NodePair("user", DOM.Text("")),
          TableView.NodePair("role", DOM.Text("Juror")),
        ]
      ),
      // 4. Empty first cell and empty rowID -> "Select row" and no data-row-label
      TableView.Row(
        id: "",
        cells: ["user": "", "role": "Guest"]
      ),
      // 5. Explicit selectionLabel on empty first cell -> uses explicit label for both
      TableView.Row(
        id: "u5",
        cells: ["user": "", "role": "Doyen"],
        selectionLabel: "Select user Bob"
      ),
    ]

    let (root, _) = try capture {
      TableView(
        captionContent: "Users",
        columns: columns,
        data: rows,
        selectionMode: .multiple
      ).build()
    }
    let bodyRows = descendants(of: root).filter { $0.tag == "tr" && hasClass("table-row", in: $0) }
    XCTAssertEqual(bodyRows.count, 5)

    func checkboxLabelText(in tr: DOM.Element) throws -> String {
      let label = try XCTUnwrap(descendants(of: tr).first { $0.tag == "label" })
      return plainText(of: label)
    }

    // Row 1: explicit selectionLabel + single custom data-row-label (no duplicate attribute).
    XCTAssertEqual(try checkboxLabelText(in: bodyRows[0]), "Select user Jane")
    XCTAssertEqual(attributes("data-row-label", in: bodyRows[0]), ["jane_handle"])

    // Row 2: auto-derived from first column full text (ignoring compact span).
    XCTAssertEqual(try checkboxLabelText(in: bodyRows[1]), "Select Alice Smith")
    XCTAssertEqual(attribute("data-row-label", in: bodyRows[1]), "Alice Smith")

    // Row 3: empty first column falls back to rowID.
    XCTAssertEqual(try checkboxLabelText(in: bodyRows[2]), "Select row 123")
    XCTAssertEqual(attribute("data-row-label", in: bodyRows[2]), "123")

    // Row 4: empty first column and empty rowID falls back to "Select row" and omits data-row-label.
    XCTAssertEqual(try checkboxLabelText(in: bodyRows[3]), "Select row")
    XCTAssertNil(attribute("data-row-label", in: bodyRows[3]))

    // Row 5: explicit selectionLabel with empty first cell populates both label and data-row-label.
    XCTAssertEqual(try checkboxLabelText(in: bodyRows[4]), "Select user Bob")
    XCTAssertEqual(attribute("data-row-label", in: bodyRows[4]), "Select user Bob")

    // TableRowView initializer also accepts explicit selectionLabel.
    let rowFromView = TableView.Row(
      TableRowView(id: "trv-1", cells: [TableCellView(columnID: "user", .text("Carol"))]),
      selectionLabel: "Select user Carol"
    )
    XCTAssertEqual(rowFromView.selectionLabel, "Select user Carol")

    // Single selection mode (RadioView) uses the exact same selectionLabel contract.
    let (singleRoot, _) = try capture {
      TableView(
        captionContent: "Single selection",
        columns: columns,
        data: [rows[0], rows[1]],
        selectionMode: .single
      ).build()
    }
    let singleRows = descendants(of: singleRoot).filter { $0.tag == "tr" && hasClass("table-row", in: $0) }
    XCTAssertEqual(try checkboxLabelText(in: singleRows[0]), "Select user Jane")
    XCTAssertEqual(try checkboxLabelText(in: singleRows[1]), "Select Alice Smith")
  }

  // MARK: - F39: Persistent server pagination footer at 0 rows and 1 page

  func testServerPaginatedTablePersistsFooterAndDisabledPagerAtZeroRowsAndOnePage() throws {
    let columns = [TableView.Column(id: "title", label: "Title")]
    let query = TableView.ServerQuery(path: "/biblio-records")

    // 0 rows, 0 pages -> "Showing results 0–0 of 0" + disabled prev/next PaginationView.
    let (emptyRoot, rawCSS) = try capture {
      TableView(
        captionContent: "Biblio-records",
        columns: columns,
        data: [],
        paginate: true,
        paginationPosition: .both,
        paginationSizeDefault: 100,
        totalItems: 0,
        totalPages: 0,
        currentPage: 1,
        serverQuery: query
      ).build()
    }

    let emptyFooters = descendants(of: emptyRoot).filter { hasClass("pagination-footer-view", in: $0) }
    XCTAssertEqual(emptyFooters.count, 2)
    for footer in emptyFooters {
      let info = try XCTUnwrap(descendants(of: footer).first { hasClass("pagination-info", in: $0) })
      XCTAssertEqual(plainText(of: info), "Showing results 0–0 of 0")

      let pager = try XCTUnwrap(descendants(of: footer).first { hasClass("pagination-view", in: $0) })
      XCTAssertEqual(attribute("data-pager-kind", in: pager), "")
      XCTAssertEqual(attribute("data-index", in: pager), "1")
      XCTAssertEqual(attribute("data-count", in: pager), "1")

      let prev = try XCTUnwrap(descendants(of: pager).first { hasClass("pagination-prev", in: $0) })
      let next = try XCTUnwrap(descendants(of: pager).first { hasClass("pagination-next", in: $0) })
      XCTAssertNotNil(attribute("disabled", in: prev))
      XCTAssertNotNil(attribute("disabled", in: next))
      XCTAssertTrue(hasClass("pagination-disabled", in: prev))
      XCTAssertTrue(hasClass("pagination-disabled", in: next))
    }

    // Empty table pagination must NOT be dimmed or disabled by opacity:0.5 / pointer-events:none.
    let css = compactCSS(rawCSS)
    XCTAssertFalse(css.contains(".table-empty .table-pagination"), css)
    XCTAssertTrue(css.contains(".table-pending .table-pagination"), css)

    XCTAssertEqual(PaginationFooterView.showingResultsInfo(start: 0, end: 0, total: 0), "Showing results 0–0 of 0")
    XCTAssertEqual(PaginationFooterView.showingResultsInfo(start: 1, end: 100, total: 1250), "Showing results 1–100 of 1,250")

    // 1 page with 1 row -> "Showing results 1–1 of 1" + disabled prev/next PaginationView.
    let (onePageRoot, _) = try capture {
      TableView(
        captionContent: "Biblio-records",
        columns: columns,
        data: [TableView.Row(id: "r1", cells: ["title": "Hamlet Q1"])],
        paginate: true,
        paginationSizeDefault: 100,
        totalItems: 1,
        totalPages: 1,
        currentPage: 1,
        serverQuery: query
      ).build()
    }
    let onePageFooter = try XCTUnwrap(
      descendants(of: onePageRoot).first { hasClass("pagination-footer-view", in: $0) }
    )
    let onePageInfo = try XCTUnwrap(
      descendants(of: onePageFooter).first { hasClass("pagination-info", in: $0) }
    )
    XCTAssertEqual(plainText(of: onePageInfo), "Showing results 1–1 of 1")
    let onePagePager = try XCTUnwrap(
      descendants(of: onePageFooter).first { hasClass("pagination-view", in: $0) }
    )
    XCTAssertEqual(attribute("data-pager-kind", in: onePagePager), "")
    XCTAssertEqual(attribute("data-count", in: onePagePager), "1")
    let onePagePrev = try XCTUnwrap(
      descendants(of: onePagePager).first { hasClass("pagination-prev", in: $0) }
    )
    let onePageNext = try XCTUnwrap(
      descendants(of: onePagePager).first { hasClass("pagination-next", in: $0) }
    )
    XCTAssertNotNil(attribute("disabled", in: onePagePrev))
    XCTAssertNotNil(attribute("disabled", in: onePageNext))
  }

  // MARK: - F34, F35, F36: Coarse-pointer resizer, scoped overflow/flex layout & alignment specificity

  func testTableCSSFixesAlignmentSpecificityComponentFlexLayoutAndCoarseResizers() throws {
    let columns = [
      TableView.Column(id: "label", label: "Label", sortable: true, align: .start),
      TableView.Column(id: "count", label: "Count", sortable: true, align: .number),
      TableView.Column(id: "badge", label: "Badge", sortable: false, align: .center),
    ]
    let rows = [
      TableView.Row(id: "1", cells: ["label": "Alpha", "count": "42", "badge": "OK"])
    ]
    let (_, rawCSS) = try capture {
      TableView(
        captionContent: "Metrics",
        columns: columns,
        data: rows,
        selectionMode: .multiple
      ).build()
    }
    let css = compactCSS(rawCSS)
    let rules = css.components(separatedBy: "}")

    // F36: Equal/higher-specificity cell alignment rules for number, end, and center.
    XCTAssertTrue(css.contains(".table-view .table-tbody td[data-align='number']"), css)
    XCTAssertTrue(css.contains(".table-view .table-tbody td[data-align='end']"), css)
    XCTAssertTrue(css.contains(".table-view .table-tbody td[data-align='center']"), css)
    XCTAssertTrue(css.contains(".table-view .table-thead th[data-align='number']"), css)
    XCTAssertTrue(css.contains(".table-view .table-thead th[data-align='center']"), css)
    XCTAssertTrue(css.contains(".table-view .table-tfoot td[data-align='number']"), css)

    let endHeaderAlign = try XCTUnwrap(
      rules.first { $0.contains(".table-thead th[data-align='number'] > .table-sort-button") },
      css
    )
    XCTAssertTrue(endHeaderAlign.contains("margin-inline-start:auto"), endHeaderAlign)
    XCTAssertTrue(
      endHeaderAlign.contains(".table-thead th[data-align='number'] > .table-header-label"),
      endHeaderAlign
    )

    let centerHeaderAlign = try XCTUnwrap(
      rules.first { $0.contains(".table-thead th[data-align='center'] > .table-sort-button") },
      css
    )
    XCTAssertTrue(centerHeaderAlign.contains("margin-inline:auto"), centerHeaderAlign)

    // F35: No rule applies `display:block` to `.table-sort-button` or `.table-selection-container`.
    for rule in rules {
      guard rule.contains("display:block") else { continue }
      let parts = rule.components(separatedBy: "{")
      let selectorPart = (parts.count >= 2 ? parts[parts.count - 2] : parts.first) ?? ""
      XCTAssertFalse(
        selectorPart.contains("table-sort-button"),
        "display:block must not target .table-sort-button: \(rule)"
      )
      XCTAssertFalse(
        selectorPart.contains("th > button"),
        "display:block must not target th > button: \(rule)"
      )
      XCTAssertFalse(
        selectorPart.contains("td > div") && !selectorPart.contains(":not(.table-selection-container)"),
        "td > div display:block fallback must exclude .table-selection-container: \(rule)"
      )
    }

    // F35: Owned flex components retain flex display & gap/centering.
    let sortButtonRule = try XCTUnwrap(
      rules.first { $0.trimmingCharacters(in: .whitespaces).hasPrefix(".table-view .table-sort-button{") },
      css
    )
    XCTAssertTrue(sortButtonRule.contains("display:flex"), sortButtonRule)
    XCTAssertTrue(sortButtonRule.contains("gap:var(--spacing-8)"), sortButtonRule)

    let selectionContainerRule = try XCTUnwrap(
      rules.first { $0.trimmingCharacters(in: .whitespaces).hasPrefix(".table-view .table-selection-container{") },
      css
    )
    XCTAssertTrue(selectionContainerRule.contains("display:flex"), selectionContainerRule)
    XCTAssertTrue(selectionContainerRule.contains("align-items:center"), selectionContainerRule)
    XCTAssertTrue(selectionContainerRule.contains("justify-content:center"), selectionContainerRule)

    // F35: Generic fallbacks use zero-specificity `:where(...)`.
    XCTAssertTrue(
      css.contains(
        ":where(.table-view .table-table td > div:not(.table-resizer):not(.table-empty-state-content):not(.table-selection-container))"
      ),
      css
    )
    XCTAssertTrue(
      css.contains(
        ":where(.table-view .table-table th > button:not(.table-group-toggle):not(.table-sort-button))"
      ),
      css
    )

    // F34: Coarse-pointer resizer expands vertical & horizontal touch hit area while capping selection column.
    XCTAssertTrue(css.contains("@media (pointer:coarse)") || css.contains("@media (pointer: coarse)"), css)
    XCTAssertTrue(css.contains("background-clip:content-box!important") || css.contains("background-clip:content-box !important"), css)
    XCTAssertTrue(css.contains("var(--min-size-interactive-touch)"), css)
    XCTAssertTrue(css.contains(".table-selection-header .table-resizer"), css)
  }
}
