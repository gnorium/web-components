import CSSBuilder
import DOMBuilder
import DesignTokens
import HTMLBuilder
import WebTypes
import XCTest
@testable import WebComponents

final class TablePaginationSortingAndSelectionTests: XCTestCase {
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

  private func plainText(of node: DOM.Node) -> String {
    if let text = node as? DOM.Text { return text.content }
    guard let element = node as? DOM.Element else { return "" }
    return element.children.map { plainText(of: $0) }.joined()
  }

  // MARK: - Clamped & overflow-safe pagination arithmetic

  func testExtremeAndStaleCurrentPagesClampWithoutOverflow() throws {
    let columns = [TableView.Column(id: "name", label: "Name")]
    let rows = [
      TableView.Row(id: "1", cells: ["name": "Alpha"]),
      TableView.Row(id: "2", cells: ["name": "Beta"]),
    ]

    // Int.max currentPage with 150 total items clamps cleanly to page 2 without trapping.
    let (extremeRoot, _) = try capture {
      TableView(
        captionContent: "Records",
        columns: columns,
        data: rows,
        paginate: true,
        paginationSizeDefault: 100,
        totalItems: 150,
        currentPage: Int.max,
        serverQuery: TableView.ServerQuery(path: "/records")
      ).build()
    }
    XCTAssertEqual(attribute("data-current-page", in: extremeRoot), "2")
    let extremeInfo = try XCTUnwrap(
      descendants(of: extremeRoot).first { hasClass("pagination-info", in: $0) }
    )
    XCTAssertEqual(plainText(of: extremeInfo), "Showing results 101–150 of 150")

    // Stale page 8 against 150 items normalizes to page 2 consistently across range, input, and links.
    let (staleRoot, _) = try capture {
      TableView(
        captionContent: "Records",
        columns: columns,
        data: rows,
        paginate: true,
        paginationSizeDefault: 100,
        totalItems: 150,
        currentPage: 8,
        serverQuery: TableView.ServerQuery(path: "/records")
      ).build()
    }
    XCTAssertEqual(attribute("data-current-page", in: staleRoot), "2")
    let staleInfo = try XCTUnwrap(
      descendants(of: staleRoot).first { hasClass("pagination-info", in: $0) }
    )
    XCTAssertEqual(plainText(of: staleInfo), "Showing results 101–150 of 150")
    let stalePager = try XCTUnwrap(
      descendants(of: staleRoot).first { hasClass("pagination-view", in: $0) }
    )
    XCTAssertEqual(attribute("data-index", in: stalePager), "2")
    XCTAssertEqual(attribute("data-count", in: stalePager), "2")
    let stalePrev = try XCTUnwrap(descendants(of: stalePager).first { hasClass("pagination-prev", in: $0) })
    let staleNext = try XCTUnwrap(descendants(of: stalePager).first { hasClass("pagination-next", in: $0) })
    XCTAssertEqual(attribute("href", in: stalePrev), "/records?page=1")
    XCTAssertNotNil(attribute("disabled", in: staleNext))

    // Int.max totalPages with Int.max currentPage does not trap on multiplication or next-page increment.
    let (maxBoundsRoot, _) = try capture {
      TableView(
        captionContent: "Huge",
        columns: columns,
        data: rows,
        paginate: true,
        paginationSizeDefault: 100,
        totalItems: Int.max,
        totalPages: Int.max,
        currentPage: Int.max,
        serverQuery: TableView.ServerQuery(path: "/records")
      ).build()
    }
    XCTAssertEqual(attribute("data-current-page", in: maxBoundsRoot), String(Int.max))

    // Int.min currentPage clamps to 1 without underflow.
    let (minPageRoot, _) = try capture {
      TableView(
        captionContent: "Records",
        columns: columns,
        data: rows,
        paginate: true,
        paginationSizeDefault: 100,
        totalItems: 150,
        currentPage: Int.min,
        serverQuery: TableView.ServerQuery(path: "/records")
      ).build()
    }
    XCTAssertEqual(attribute("data-current-page", in: minPageRoot), "1")

    // PaginationFooterView.showingResultsInfo clamps start <= total so stale inputs never exceed total.
    XCTAssertEqual(
      PaginationFooterView.showingResultsInfo(start: 701, end: 150, total: 150),
      "Showing results 150–150 of 150"
    )
  }

  // MARK: - Item-count sources for server totals and custom tbody

  func testServerTotalItemsDerivesDefaultPageCountAndCustomTbodyOmitsZeroTotal() throws {
    let columns = [TableView.Column(id: "name", label: "Name")]
    let hundredRows = (1...100).map { TableView.Row(id: "\($0)", cells: ["name": "Item \($0)"]) }

    // Server-paged table with 100 rows, totalItems: 350, totalPages: nil -> 4 pages.
    let (serverRoot, _) = try capture {
      TableView(
        captionContent: "Server items",
        columns: columns,
        data: hundredRows,
        paginate: true,
        paginationSizeDefault: 100,
        totalItems: 350,
        currentPage: 1,
        serverQuery: TableView.ServerQuery(path: "/items")
      ).build()
    }
    let serverPager = try XCTUnwrap(
      descendants(of: serverRoot).first { hasClass("pagination-view", in: $0) }
    )
    XCTAssertEqual(attribute("data-count", in: serverPager), "4")
    XCTAssertEqual(attribute("data-total-items", in: serverRoot), "350")
    let serverNext = try XCTUnwrap(descendants(of: serverPager).first { hasClass("pagination-next", in: $0) })
    XCTAssertEqual(attribute("href", in: serverNext), "/items?page=2")

    // Client-paged table with 250 custom tbody rows and empty data -> 3 pages, no data-total-items="0".
    let (customRoot, _) = try capture {
      TableView(
        captionContent: "Custom rows",
        columns: columns,
        data: [],
        paginate: true,
        paginationSizeDefault: 100,
        tbody: {
          for i in 1...250 {
            tr {
              td { "Row \(i)" }
            }
          }
        }
      ).build()
    }
    XCTAssertNil(attribute("data-total-items", in: customRoot))
    let customPager = try XCTUnwrap(
      descendants(of: customRoot).first { hasClass("pagination-view", in: $0) }
    )
    XCTAssertEqual(attribute("data-count", in: customPager), "3")
    let customInfo = try XCTUnwrap(
      descendants(of: customRoot).first { hasClass("pagination-info", in: $0) }
    )
    XCTAssertEqual(plainText(of: customInfo), "Showing results 1–100 of 250")
  }

  // MARK: - Server pagination baseURL preserves filter and sort

  func testServerPaginatedTablePassesBaseURLToBothPagers() throws {
    let columns = [TableView.Column(id: "title", label: "Title")]
    let rows = [TableView.Row(id: "1", cells: ["title": "Hamlet"])]
    let query = TableView.ServerQuery(
      path: "/records",
      parameters: [.init(name: "status", value: "open")]
    )
    let sort = TableView.Sort(columnID: "title", direction: .descending)

    let (root, _) = try capture {
      TableView(
        captionContent: "Filtered",
        columns: columns,
        data: rows,
        sort: sort,
        paginate: true,
        paginationPosition: .both,
        paginationSizeDefault: 100,
        totalItems: 300,
        totalPages: 3,
        currentPage: 2,
        serverQuery: query
      ).build()
    }

    let pagers = descendants(of: root).filter { hasClass("pagination-view", in: $0) }
    XCTAssertEqual(pagers.count, 2)
    let expectedBase = "/records?status=open&sort=title&order=desc&page=2"
    for pager in pagers {
      XCTAssertEqual(attribute("data-page-base-url", in: pager), expectedBase)
      XCTAssertEqual(
        PaginationURL.resolvingPage("3", baseURL: attribute("data-page-base-url", in: pager), currentURL: "/other"),
        "/records?status=open&sort=title&order=desc&page=3"
      )
    }
  }

  // MARK: - Per-table single-selection radio group isolation

  func testSingleSelectionTablesUseDistinctRadioNamesWhileMultiSelectKeepsRowSelectionName() throws {
    let columns = [TableView.Column(id: "name", label: "Name")]
    let rows = [
      TableView.Row(id: "r1", cells: ["name": "First"]),
      TableView.Row(id: "r2", cells: ["name": "Second"]),
    ]

    let (singleOne, _) = try capture {
      TableView(captionContent: "One", columns: columns, data: rows, selectionMode: .single).build()
    }
    let (singleTwo, _) = try capture {
      TableView(captionContent: "Two", columns: columns, data: rows, selectionMode: .single).build()
    }

    let radiosOne = descendants(of: singleOne).filter { $0.tag == "input" && attribute("type", in: $0) == "radio" }
    let radiosTwo = descendants(of: singleTwo).filter { $0.tag == "input" && attribute("type", in: $0) == "radio" }
    XCTAssertEqual(radiosOne.count, 2)
    XCTAssertEqual(radiosTwo.count, 2)

    let groupOne = try XCTUnwrap(attribute("name", in: radiosOne[0]))
    let groupTwo = try XCTUnwrap(attribute("name", in: radiosTwo[0]))
    XCTAssertEqual(attribute("name", in: radiosOne[1]), groupOne)
    XCTAssertEqual(attribute("name", in: radiosTwo[1]), groupTwo)
    XCTAssertNotEqual(groupOne, groupTwo)
    XCTAssertNotEqual(groupOne, "row-selection")
    XCTAssertEqual(attribute("data-table-row-selection", in: radiosOne[0]), "true")
    XCTAssertEqual(attribute("data-table-row-selection", in: radiosTwo[0]), "true")

    let (multiRoot, _) = try capture {
      TableView(captionContent: "Multi", columns: columns, data: rows, selectionMode: .multiple).build()
    }
    let checkboxes = descendants(of: multiRoot).filter {
      $0.tag == "input" && attribute("type", in: $0) == "checkbox" && attribute("name", in: $0) != "select-all"
    }
    XCTAssertEqual(checkboxes.count, 2)
    for checkbox in checkboxes {
      XCTAssertEqual(attribute("name", in: checkbox), "row-selection")
      XCTAssertEqual(attribute("data-table-row-selection", in: checkbox), "true")
    }
  }

  // MARK: - Strict weak ordering for mixed machine sort keys

  func testPrecedesSortKeySatisfiesStrictWeakOrderingAcrossMixedKeys() {
    let keys: [(text: String, valued: Bool)] = [
      ("-10", true),
      ("0", true),
      ("2", true),
      ("10", true),
      ("11a", true),
      ("2b", true),
      ("alpha", true),
      ("", true),
      ("   ", true),
      ("1,000", false),
      ("200", false),
      ("beta", false),
      ("", false),
      ("—", false),
    ]

    for ascending in [true, false] {
      func less(_ a: (text: String, valued: Bool), _ b: (text: String, valued: Bool)) -> Bool {
        TableView.precedesSortKey(a, b, ascending: ascending)
      }

      // Irreflexivity and asymmetry
      for a in keys {
        XCTAssertFalse(less(a, a), "Irreflexivity failed for \(a)")
        for b in keys {
          if less(a, b) {
            XCTAssertFalse(less(b, a), "Asymmetry failed for \(a) vs \(b)")
          }
        }
      }

      // Transitivity and transitivity of incomparability
      for a in keys {
        for b in keys {
          for c in keys {
            if less(a, b) && less(b, c) {
              XCTAssertTrue(less(a, c), "Transitivity failed for \(a) < \(b) < \(c) ascending=\(ascending)")
            }
            let eqAB = !less(a, b) && !less(b, a)
            let eqBC = !less(b, c) && !less(c, b)
            if eqAB && eqBC {
              XCTAssertFalse(less(a, c), "Incomparability transitivity failed for \(a) ~ \(b) ~ \(c)")
              XCTAssertFalse(less(c, a), "Incomparability transitivity failed for \(a) ~ \(b) ~ \(c)")
            }
          }
        }
      }
    }

    // Specific cycle-free ordering for ["2", "10", "11a"]
    var mixed = ["11a", "10", "2", ""]
    mixed.sort { TableView.precedesSortKey(($0, true), ($1, true), ascending: true) }
    XCTAssertEqual(mixed, ["2", "10", "11a", ""])

    mixed.sort { TableView.precedesSortKey(($0, true), ($1, true), ascending: false) }
    XCTAssertEqual(mixed, ["11a", "10", "2", ""])
  }
}
