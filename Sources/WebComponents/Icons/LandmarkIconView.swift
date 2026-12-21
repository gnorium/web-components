import CSSBuilder
import CSSOMBuilder
import DOMBuilder
import EmbeddedSwiftUtilities
import HTMLBuilder
import SVGBuilder
import WebTypes

/// Lucide's `landmark` (ISC; THIRD_PARTY_NOTICES.md): Scriptorium's room mark.
/// Lucide's own geometry, carried flat into the house box (1024 square, round
/// caps and joins, tight to the box).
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
      path().d(M(155.68, 841.95), H(868.32))
      path().d(M(274.46, 683.59), V(406.46))
      path().d(M(432.82, 683.59), V(406.46))
      path().d(M(591.18, 683.59), V(406.46))
      path().d(M(749.54, 683.59), V(406.46))
      path().d(M(512, 54.1), L(849.71, 248.09), H(174.29), Z())
    }
    .class(stringIsEmpty(`class`) ? "landmark-icon-view" : "landmark-icon-view \(`class`)")
    .style { width(iconSize) }
    .viewBox(0, 0, 1024, 889)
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
