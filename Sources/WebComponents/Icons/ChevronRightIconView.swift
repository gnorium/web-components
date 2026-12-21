import CSSBuilder
import CSSOMBuilder
import DesignTokens
import DOMBuilder
import HTMLBuilder
import SVGBuilder
import WebTypes
import EmbeddedSwiftUtilities

/// Lucide's `chevron-right` (ISC; THIRD_PARTY_NOTICES.md): Lucide's
/// `chevron-right` (ISC; THIRD_PARTY_NOTICES.md). Lucide's own geometry
/// (lucide-static 1.60.0), carried flat into the house box: the long edge 1024,
/// the house stroke (`iconStrokeWidth`), butt caps and miter joins, tight to the box
/// (user, 2026-10-26).
public struct ChevronRightIconView: HTMLContent {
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
      path().d(M(32.91, 990.55), L(511.45, 512), L(32.91, 33.45))
    }
    .class(stringIsEmpty(`class`) ? "chevron-right-icon-view" : "chevron-right-icon-view \(`class`)")
    .style { height(iconSize) }
    .viewBox(0, 0, 577, 1024)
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
