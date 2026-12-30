import CSSBuilder
import CSSOMBuilder
import DesignTokens
import DOMBuilder
import EmbeddedSwiftUtilities
import HTMLBuilder
import SVGBuilder
import WebTypes

/// Lucide's `delete` (ISC; THIRD_PARTY_NOTICES.md): Lucide's `delete` (ISC;
/// THIRD_PARTY_NOTICES.md). Lucide's own geometry (lucide-static 1.60.0),
/// carried flat into the house box: the long edge 1024, the house stroke
/// (`iconStrokeWidth`), butt caps and miter joins, tight to the box (user,
/// 2026-10-26).
public struct DeleteIconView: HTMLContent {
  let `class`: String
  let iconSize: CSS.Length

  public init(
    class: String = "",
    size: CSS.Length
  ) {
    self.class = `class`
    self.iconSize = size
  }

  public func build() -> DOM.Node {
    svg {
      path().d(M(445.28, 47.23), L(411.08, 47.23), L(105.38, 324.52), L(69.36, 357.33), L(385.74, 644.5), L(411.08, 667.45), L(888.32, 667.45), L(976.93, 667.45), L(976.93, 135.84), L(976.93, 47.23), Z())
      path().d(M(500.977, 191.538), L(832.633, 523.182))
      path().d(M(832.633, 191.538), L(500.977, 523.182))
    }
    .class(stringIsEmpty(`class`) ? "delete-icon-view" : "delete-icon-view \(`class`)")
    .style { width(iconSize) }
    .viewBox(0, 0, 1024, 714)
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
