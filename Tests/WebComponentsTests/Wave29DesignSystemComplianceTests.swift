import CSSBuilder
import DOMBuilder
import DesignTokens
import Foundation
import HTMLBuilder
import WebTypes
import XCTest
@testable import WebComponents

/// Wave 29 (WP-29E, Audit #35 Findings #27, #28, #29):
/// Verifies 4px spacing grid normalization (`ComboboxView`, `PaginationView`),
/// flex-gap conversion without inter-sibling margins (`CheckboxView`,
/// `MarkdownView`), and kebab-case `-view` root class ownership while
/// preserving existing caller hooks (`DiffLabelView`, `PaginationFooterView`).
final class Wave29DesignSystemComplianceTests: XCTestCase {
  private func capture(_ build: () -> DOM.Node) throws -> (root: DOM.Element, css: String) {
    var node: DOM.Node?
    let sheets = HTMLGlobalStyle.collecting { node = build() }.currentStyleSheets()
    return (try XCTUnwrap(node as? DOM.Element), sheets.map(\.css).joined(separator: "\n"))
  }

  private func attribute(_ name: String, in element: DOM.Element) -> String? {
    element.attributes.first { $0.0 == name }?.1
  }

  private func classList(of element: DOM.Element) -> [String] {
    guard let classes = attribute("class", in: element) else { return [] }
    return classes.split(whereSeparator: \.isWhitespace).map(String.init)
  }

  private func hasClass(_ className: String, in element: DOM.Element) -> Bool {
    classList(of: element).contains(className)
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

  // MARK: - Finding #27: 4px grid normalization (ComboboxView, PaginationView)

  func testComboboxAndPaginationUse4pxGridGapsWithNoSpacing2() throws {
    let (_, comboboxRawCSS) = try capture {
      ComboboxView(
        id: "provider",
        name: "provider",
        label: "Provider",
        options: [ComboboxView.Option(value: "a", display: "Alpha", altDisplay: "First")]
      ).build()
    }
    let comboboxCSS = compactCSS(comboboxRawCSS)
    XCTAssertFalse(comboboxCSS.contains("--spacing-2"), comboboxCSS)

    let comboboxOptionRule = try XCTUnwrap(
      comboboxCSS.components(separatedBy: "}").first { $0.contains(".combobox-view .combobox-option{") },
      "Missing .combobox-option rule in CSS: \(comboboxCSS)"
    )
    XCTAssertTrue(comboboxOptionRule.contains("gap:var(--spacing-4)"), comboboxOptionRule)

    let (_, paginationRawCSS) = try capture {
      PaginationView(currentPage: 1, totalPages: 5, size: .medium).build()
    }
    let paginationCSS = compactCSS(paginationRawCSS)
    XCTAssertFalse(paginationCSS.contains("--spacing-2"), paginationCSS)

    let phoneGapRule = try XCTUnwrap(
      paginationCSS.components(separatedBy: "}").first {
        $0.contains(".pagination-view.pagination-size-medium")
          && $0.contains(".pagination-view.pagination-size-normal")
      },
      "Missing phone breakpoint gap rule in CSS: \(paginationCSS)"
    )
    XCTAssertTrue(phoneGapRule.contains("gap:var(--spacing-4) !important"), phoneGapRule)
  }

  // MARK: - Finding #28: Flex-gap conversion without inter-sibling margins (CheckboxView, MarkdownView)

  func testCheckboxViewEmitsNoInterSiblingMargins() throws {
    let (_, stackedRawCSS) = try capture {
      CheckboxView(id: "stacked-box", name: "stacked-box") { "Stacked" }.build()
    }
    let (_, inlineRawCSS) = try capture {
      CheckboxView(id: "inline-box", name: "inline-box", inline: true) { "Inline" }.build()
    }
    XCTAssertEqual(stackedRawCSS, inlineRawCSS)

    let css = compactCSS(stackedRawCSS)
    XCTAssertFalse(css.contains("margin-block-end"), css)
    XCTAssertFalse(css.contains("margin-inline-end"), css)
    XCTAssertFalse(css.contains(":last-child"), css)

    let blockCheckboxRule = try XCTUnwrap(
      css.components(separatedBy: "}").first { $0.contains(".checkbox-view[data-inline='false']{") },
      "Missing non-inline checkbox rule in CSS: \(css)"
    )
    XCTAssertTrue(blockCheckboxRule.contains("min-height:\(minSizeInputBinary.value)"), blockCheckboxRule)
  }

  func testMarkdownViewUsesFlexGapWithoutInterSiblingMargins() throws {
    let (_, rawCSS) = try capture {
      MarkdownView("# Heading\n\n## Subheading\n\n- One\n- Two\n\n---\n").build()
    }
    let css = compactCSS(rawCSS)
    let rules = css.components(separatedBy: "}")

    XCTAssertFalse(css.contains("margin-top"), css)
    XCTAssertFalse(css.contains("margin:var(--spacing-4) 0"), css)
    XCTAssertFalse(css.contains("margin:var(--spacing-8) 0"), css)
    XCTAssertFalse(css.contains(".markdown-view h1:not(:first-child)"), css)
    XCTAssertFalse(css.contains(".markdown-view h2:not(:first-child)"), css)
    XCTAssertFalse(css.contains(".markdown-view h3:not(:first-child)"), css)

    let listRule = try XCTUnwrap(
      rules.first { $0.contains(".markdown-view ul") && $0.contains(".markdown-view ol") },
      "Missing .markdown-view ul/ol rule in CSS: \(css)"
    )
    XCTAssertTrue(listRule.contains("display:flex"), listRule)
    XCTAssertTrue(listRule.contains("flex-direction:column"), listRule)
    XCTAssertTrue(listRule.contains("gap:var(--spacing-4)"), listRule)
    XCTAssertTrue(listRule.contains("margin:0"), listRule)

    let listItemRule = try XCTUnwrap(
      rules.first { $0.contains(".markdown-view li{") },
      "Missing .markdown-view li rule in CSS: \(css)"
    )
    XCTAssertTrue(listItemRule.contains("margin:0"), listItemRule)
    XCTAssertFalse(listItemRule.contains("var(--spacing-4)"), listItemRule)

    let hrRule = try XCTUnwrap(
      rules.first { $0.contains(".markdown-view hr{") },
      "Missing .markdown-view hr rule in CSS: \(css)"
    )
    XCTAssertTrue(hrRule.contains("margin:0"), hrRule)
    XCTAssertFalse(hrRule.contains("var(--spacing-8)"), hrRule)
  }

  // MARK: - Finding #29: Kebab-case -view root classes (DiffLabelView, PaginationFooterView)

  func testDiffLabelViewCarriesKebabRootClassAndPreservesDiffLabel() throws {
    let (plain, _) = try capture {
      DiffLabelView().build()
    }
    XCTAssertEqual(plain.tag, "span")
    XCTAssertTrue(hasClass("diff-label-view", in: plain))
    XCTAssertTrue(hasClass("diff-label", in: plain))
    XCTAssertTrue(hasClass("icon-label-view", in: plain))

    let (custom, _) = try capture {
      DiffLabelView("Origin diff:", class: "custom-diff").build()
    }
    XCTAssertEqual(custom.tag, "span")
    XCTAssertTrue(hasClass("diff-label-view", in: custom))
    XCTAssertTrue(hasClass("diff-label", in: custom))
    XCTAssertTrue(hasClass("icon-label-view", in: custom))
    XCTAssertTrue(hasClass("custom-diff", in: custom))
  }

  func testPaginationFooterViewCarriesKebabRootClassAndPreservesTablePagination() throws {
    let (plain, plainCSS) = try capture {
      PaginationFooterView(info: "1–50 of 50", pagination: nil).build()
    }
    XCTAssertEqual(plain.tag, "div")
    XCTAssertEqual(classList(of: plain).first, "pagination-footer-view")
    XCTAssertTrue(hasClass("pagination-footer-view", in: plain))
    XCTAssertTrue(hasClass("table-pagination", in: plain))

    let (extra, extraCSS) = try capture {
      PaginationFooterView(info: "1–50 of 50", pagination: nil, class: "table-pagination-top").build()
    }
    XCTAssertEqual(classList(of: extra).first, "pagination-footer-view")
    XCTAssertTrue(hasClass("pagination-footer-view", in: extra))
    XCTAssertTrue(hasClass("table-pagination", in: extra))
    XCTAssertTrue(hasClass("table-pagination-top", in: extra))
    XCTAssertEqual(plainCSS, extraCSS)

    let (withPager, withPagerRawCSS) = try capture {
      PaginationFooterView(
        info: "1–100 of 200",
        pagination: PaginationView(currentPage: 1, totalPages: 2, class: "table-pagination-controls"),
        class: "table-pagination-bottom"
      ).build()
    }
    XCTAssertEqual(classList(of: withPager).first, "pagination-footer-view")
    XCTAssertTrue(hasClass("pagination-footer-view", in: withPager))
    XCTAssertTrue(hasClass("table-pagination", in: withPager))
    XCTAssertTrue(hasClass("table-pagination-bottom", in: withPager))

    let css = compactCSS(withPagerRawCSS)
    XCTAssertTrue(css.contains(".pagination-footer-view{"), css)
    XCTAssertTrue(css.contains(".pagination-footer-view .pagination-info{"), css)
    XCTAssertTrue(css.contains(".pagination-footer-view .table-pagination-controls{"), css)
  }
}
