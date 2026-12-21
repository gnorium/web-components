import CSSBuilder
import CSSOMBuilder
import DesignTokens
import DOMBuilder
import EmbeddedSwiftUtilities
import HTMLBuilder
import SVGBuilder
import WebTypes

/// Lucide's `chevron-up` (ISC; THIRD_PARTY_NOTICES.md): Collapse / compress
/// glyph. Lucide's own geometry (lucide-static 1.60.0), carried flat into the
/// house box: the long edge 1024, the house stroke (`iconStrokeWidth`), round
/// caps and joins, tight to the box (user, 2026-10-26). Available on SERVER +
/// CLIENT: the live trace builds the compaction card with it, as the server
/// does.
public struct ChevronUpIconView: HTMLContent {
  let iconSize: CSS.Length
  let `class`: String

  public init(
    size: CSS.Length,
    class: String = ""
  ) {
    self.iconSize = size
    self.class = `class`
  }

  public func build() -> DOM.Node {
    svg {
      path().d(M(990.55, 544.35), L(512, 65.81), L(33.45, 544.35))
    }
    .class(stringIsEmpty(`class`) ? "chevron-up-icon-view" : "chevron-up-icon-view \(`class`)")
    .style { width(iconSize) }
    .viewBox(0, 0, 1024, 578)
    .xmlns("http://www.w3.org/2000/svg")
    .fill(.none)
    .stroke(.currentColor)
    .strokeWidth(93.09)
    .strokeLinecap(.butt)
    .strokeLinejoin(.miter)
    .ariaHidden(true)
    .build()
  }
}
