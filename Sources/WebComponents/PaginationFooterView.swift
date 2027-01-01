import CSSBuilder
import CSSOMBuilder
import DesignTokens
import DOMBuilder
import EmbeddedSwiftUtilities
import HTMLBuilder
import WebTypes

/// The footer of a paged list (user, 2026-10-24): the range at the start
/// ("1–100 of 1,000"), the pager at the end (`PaginationView`). One row; on
/// a narrow phone, the range over the pager, both centered. Every paged
/// table's footer and both thread sections' are this one component.
public struct PaginationFooterView: HTMLContent {
  public let info: String
  public let pagination: PaginationView?
  public let `class`: String

  /// - Parameters:
  ///   - info: The range text, already written.
  ///   - pagination: The pager (for paged tables, always pass a `PaginationView`
  ///     with disabled controls when there is only 1 page or 0 items so the
  ///     footer stays persistent across filter states; `nil` remains supported
  ///     for non-table lists without a pager).
  ///   - class: Extra classes on the row.
  public init(info: String, pagination: PaginationView?, class: String = "") {
    self.info = info
    self.pagination = pagination
    self.class = `class`
  }

  /// Standard range summary text for paged tables (e.g.
  /// `"Showing results 0–0 of 0"` or `"Showing results 1–100 of 1,250"`).
  public static func showingResultsInfo(start: Int, end: Int, total: Int) -> String {
    let safeTotal = max(0, total)
    let safeStart = safeTotal == 0 ? 0 : min(max(0, start), safeTotal)
    let safeEnd = safeTotal == 0 ? 0 : max(safeStart, min(end, safeTotal))
    let sRange = formatNumberWithCommas(safeStart)
    let eRange = formatNumberWithCommas(safeEnd)
    let tItems = formatNumberWithCommas(safeTotal)
    return "Showing results \(sRange)–\(eRange) of \(tItems)"
  }

  public func build() -> DOM.Node {
    div {
      div { info }
        .class("pagination-info")
      if let pagination {
        pagination
      }
    }
    .class(
      stringIsEmpty(`class`)
        ? "pagination-footer-view table-pagination"
        : stringJoin(["pagination-footer-view table-pagination ", `class`], separator: "")
    )
    .style {
      selector("&") {
        display(.flex)
        alignItems(.center)
        justifyContent(.spaceBetween)
        gap(spacing12)
        flexWrap(.wrap)
      }
      descendant(".pagination-info") {
        fontFamily(typographyFontSans)
        fontSize(fontSizeMedium16)
        lineHeight(lineHeightSmall22)
        color(colorBase)
      }
      descendant(".table-pagination-controls") {
        flexShrink(0)
        // PaginationView centers itself with `margin: 0 auto`. Here it is one
        // end of a space-between row, so the end margin has to be taken back
        // or the auto pair recenters it mid-row.
        marginInlineStart(.auto)
        marginInlineEnd(0)
      }
      // On a narrow phone the row would wrap unevenly: two lines instead,
      // the count over the pager, both centered. Wider, one row fits.
      media(maxWidth(maxWidthBreakpointPhoneNarrow)) {
        selector("&") {
          flexDirection(.column).important()
          justifyContent(.center).important()
        }
        descendant(".pagination-info") {
          textAlign(.center).important()
        }
        descendant(".table-pagination-controls") {
          marginInline(.auto).important()
        }
      }
    }
  }
}
