import CSSBuilder
import CSSOMBuilder
import DOMBuilder
import EmbeddedSwiftUtilities
import HTMLBuilder
import SVGBuilder
import WebTypes

/// Lucide's `message-square-more` (ISC; THIRD_PARTY_NOTICES.md): Scriptorium's
/// Tribunals link mark. Lucide's own geometry, carried flat into the house box
/// (long edge 1024, butt caps and miter joins, tight to the box).
public struct MessageSquareMoreIconView: HTMLContent {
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
      path().d(M(911.12, 652.18), L(911.12, 738.58), L(255.7, 738.58), L(219.91, 738.59), L(99.49, 859.02), L(47.18, 911.28), L(47.13, 133.79), L(47.13, 47.39), L(824.72, 47.39), L(911.12, 47.39), Z())
      path().d(M(263.35, 392.98), H(349.75))
      path().d(M(436.15, 392.98), H(522.54))
      path().d(M(608.94, 392.98), H(695.34))
    }
    .class(stringIsEmpty(`class`) ? "message-square-more-icon-view" : "message-square-more-icon-view \(`class`)")
    .style { width(iconSize) }
    .viewBox(0, 0, 958, 1024)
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
