import CSSBuilder
import CSSOMBuilder
import DOMBuilder
import EmbeddedSwiftUtilities
import HTMLBuilder
import SVGBuilder
import WebTypes

/// Lucide's `landmark` (ISC; THIRD_PARTY_NOTICES.md): Scriptorium's room mark.
/// Lucide's own geometry, carried flat into the house box (1024 square, butt
/// caps and miter joins, tight to the box with bottom bar equal to the
/// pediment's outer base width).
public struct LandmarkIconView: HTMLContent {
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
      path().d(M(0, 977.45), H(1024))
      path().d(M(216.2, 837.82), V(438.44))
      path().d(M(413.4, 837.82), V(438.44))
      path().d(M(610.6, 837.82), V(438.44))
      path().d(M(807.8, 837.82), V(438.44))
      path().d(M(512, 56.14), L(871.76, 298.8), H(152.24), Z())
    }
    .class(stringIsEmpty(`class`) ? "landmark-icon-view" : "landmark-icon-view \(`class`)")
    .style { height(iconSize) }
    .viewBox(0, 0, 1024, 1024)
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
