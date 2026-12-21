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
      path().d(M(93.09, 977.45), H(930.91))
      path().d(M(232.73, 791.27), V(465.45))
      path().d(M(418.91, 791.27), V(465.45))
      path().d(M(605.09, 791.27), V(465.45))
      path().d(M(791.27, 791.27), V(465.45))
      path().d(M(512, 51.2), L(909.03, 279.27), H(114.97), Z())
    }
    .class(stringIsEmpty(`class`) ? "landmark-icon-view" : "landmark-icon-view \(`class`)")
    .style { width(iconSize) }
    .viewBox(0, 0, 1024, 1024)
    .xmlns("http://www.w3.org/2000/svg")
    .fill(.none)
    .stroke(.currentColor)
    .strokeWidth(93.09)
    .strokeLinecap(.round)
    .strokeLinejoin(.round)
    .ariaHidden(true)
    .build()
  }
}
