import CSSBuilder
import CSSOMBuilder
import DesignTokens
import DOMBuilder
import EmbeddedSwiftUtilities
import HTMLBuilder
import SVGBuilder
import WebTypes

/// Lucide's `calendar` (ISC; THIRD_PARTY_NOTICES.md): Lucide's `calendar` (ISC;
/// THIRD_PARTY_NOTICES.md). Lucide's own geometry (lucide-static 1.60.0),
/// carried flat into the house box: the long edge 1024, the house stroke
/// (`iconStrokeWidth`), butt caps and miter joins, tight to the box (user,
/// 2026-10-26).
public struct CalendarIconView: HTMLContent {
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
      path().d(M(291.521, 0.01), L(291.521, 240.08))
      path().d(M(683.476, 0.01), L(683.476, 240.08))
      rect().x(46.555).y(95.539).width(881.906).height(881.906)
      path().d(M(46.555, 389.507), L(928.452, 389.507))
    }
    .class(stringIsEmpty(`class`) ? "calendar-icon-view" : "calendar-icon-view \(`class`)")
    .style { height(iconSize) }
    .viewBox(0, 0, 975.03, 1024)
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
