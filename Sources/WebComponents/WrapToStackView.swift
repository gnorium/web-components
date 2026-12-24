import HTMLBuilder

#if CLIENT
  import DOMBuilder
  import EmbeddedSwiftUtilities
  import WebAPIs
  import WebTypes
#endif

// A row of children that may not fit on one line—a button group, a page's
// links, a from → to header—is marked `data-wrap-stacked="true"` while its
// children, side by side with the row's column gap between them, are wider
// than the room the row has, and `"false"` while they fit. Each row answers
// in its own CSS: a button group stretches its buttons into a column, the
// home links stack centered, a comparison header stacks with its arrow
// turned down. Both SERVER and CLIENT: the mark is rendered with the row,
// and `WrapToStackHydration` keeps it current.
//
// The measure is the children's summed widths against the row's own width,
// not whether they have already wrapped (their `offsetTop`s): it says the
// same however the row is laid out at that moment. A stacked row's CSS may
// change its children's widths (a stretched button is the row's full width),
// so the row is measured with the mark set `"false"` first, as it lays out
// unstacked, and only then marked: the mark is never sticky.
//
// Without the hydration (the server render, no script) the mark stays
// `"false"`: a row that may not fit should wrap (`flex-wrap: wrap`) in its
// unstacked style, so it never runs off the page.
// No vertical writing mode is handled yet: the measure is the inline axis of
// horizontal text.

extension HTMLElementBuildable {
  /// Mark this row `data-wrap-stacked` while its children don't fit on one line
  /// (`WrapToStackHydration`); style its stacked layout under
  /// `&[data-wrap-stacked='true']`.
  public func wrapToStackView() -> Self {
    data("wrap-stacked", false)
  }
}

#if CLIENT
  /// The widths compared are fractional; a row whose children fit within half
  /// a pixel of it fits.
  private let wrapToStackSubpixelTolerance = 0.5

  /// Keeps each `data-wrap-stacked` row marked `"true"` while its visible
  /// children, with the row's column gap between them, are wider than the row,
  /// and `"false"` while they fit; re-measured whenever the row or any child
  /// resizes.
  public enum WrapToStackHydration {
    public static func hydrateIfPresent() {
      hydrate(in: document.body)
    }

    public static func hydrate(in root: DOM.Element) {
      var rows: [DOM.Element] = []
      for row in root.querySelectorAll("[data-wrap-stacked]") {
        guard !stringEquals(row.dataset["wrap-stacked-hydrated"] ?? "false", "true") else { continue }
        row.setAttribute(data("wrap-stacked-hydrated"), "true")
        rows.append(row)
        final class RowState: @unchecked Sendable { var queued = false }
        let state = RowState()
        row.observeResize { _, _ in
          if state.queued { return }
          state.queued = true
          _ = window.requestAnimationFrame {
            state.queued = false
            WrapToStackHydration.measureSingle(row)
          }
        }
      }
      guard !rows.isEmpty else { return }

      // Two-pass batched initial measure: unstack all visible rows, perform one
      // read pass across every row, then write final states (1 reflow vs 2N).
      var visibleRows: [DOM.Element] = []
      visibleRows.reserveCapacity(rows.count)
      for row in rows {
        if row.clientWidth > 0 { visibleRows.append(row) }
      }
      guard !visibleRows.isEmpty else { return }

      for row in visibleRows {
        row.setAttribute(data("wrap-stacked"), "false")
      }
      var stacked: [Bool] = []
      stacked.reserveCapacity(visibleRows.count)
      for row in visibleRows {
        stacked.append(exceedsWidth(row))
      }
      for (index, row) in visibleRows.enumerated() {
        row.setAttribute(data("wrap-stacked"), stacked[index] ? "true" : "false")
      }
    }

    public static func remeasure(_ row: DOM.Element) {
      measureSingle(row)
    }

    private static func measureSingle(_ row: DOM.Element) {
      guard row.isConnected, row.clientWidth > 0 else { return }
      row.setAttribute(data("wrap-stacked"), "false")
      let shouldStack = exceedsWidth(row)
      row.setAttribute(data("wrap-stacked"), shouldStack ? "true" : "false")
    }

    private static func exceedsWidth(_ row: DOM.Element) -> Bool {
      let style = window.getComputedStyle(row)
      // Use the unstacked fractional content-box width so shrink-to-fit
      // inline-flex rows aren't mismeasured against integer-rounded
      // `clientWidth` or stale widths from a prior stacked grid layout.
      let rowWidth: Double
      if let rect = row.getBoundingClientRect() {
        let bl = parseDouble(stringRemoveSuffix(style.getPropertyValue("border-left-width"), "px")) ?? 0
        let br = parseDouble(stringRemoveSuffix(style.getPropertyValue("border-right-width"), "px")) ?? 0
        let pl = parseDouble(stringRemoveSuffix(style.getPropertyValue("padding-left"), "px")) ?? 0
        let pr = parseDouble(stringRemoveSuffix(style.getPropertyValue("padding-right"), "px")) ?? 0
        let inner = rect.width - bl - br - pl - pr
        rowWidth = inner > 0 ? inner : 0
      } else {
        rowWidth = row.clientWidth
      }
      guard rowWidth > 0 else { return false }
      let gap = parseDouble(stringRemoveSuffix(style.getPropertyValue("column-gap"), "px")) ?? 0
      let children = row.querySelectorAll(":scope > *")
      var visibleCount = 0
      var required = 0.0
      for child in children {
        if child.hasAttribute("hidden") { continue }
        guard let rect = child.getBoundingClientRect(), rect.width > 0 else { continue }
        visibleCount += 1
        required += rect.width
      }
      if visibleCount > 1 { required += gap * Double(visibleCount - 1) }
      return required > rowWidth + wrapToStackSubpixelTolerance
    }
  }
#endif
