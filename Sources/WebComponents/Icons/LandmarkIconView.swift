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
      path().d("M93.09 977.45H930.91")
      path().d("M232.73 791.27V465.45")
      path().d("M418.91 791.27V465.45")
      path().d("M605.09 791.27V465.45")
      path().d("M791.27 791.27V465.45")
      path().d("M512 51.2L909.03 279.27H114.97Z")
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
