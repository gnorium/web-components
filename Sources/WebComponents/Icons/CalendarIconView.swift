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
      path().d(M(303.95, 0.86), L(303.95, 154.97))
      path().d(M(714.92, 0.86), L(714.92, 154.97))
      rect().x(47.1).y(52.22).width(924.69).height(924.69)
      path().d(M(47.1, 360.45), L(971.78, 360.45))
    }
    .class(stringIsEmpty(`class`) ? "calendar-icon-view" : "calendar-icon-view \(`class`)")
    .style { height(iconSize) }
    .viewBox(0, 0, 1019, 1024)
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
