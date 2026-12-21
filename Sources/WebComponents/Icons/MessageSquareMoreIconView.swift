import CSSBuilder
import CSSOMBuilder
import DOMBuilder
import EmbeddedSwiftUtilities
import HTMLBuilder
import SVGBuilder
import WebTypes

/// Lucide's `message-square-more` (ISC; THIRD_PARTY_NOTICES.md): Scriptorium's
/// Tribunals link mark. Lucide's own geometry, carried flat into the house box
/// (long edge 1024, round caps and joins, tight to the box).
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
      path().d("M977.45 698.18A93.09 93.09 0 0 1 884.36 791.27H271.27A93.09 93.09 0 0 0 205.45 818.55L102.96 921.04A33.05 33.05 0 0 1 46.55 897.68V139.64A93.09 93.09 0 0 1 139.64 46.55H884.36A93.09 93.09 0 0 1 977.45 139.64Z")
      path().d("M325.82 418.91H326.29")
      path().d("M512 418.91H512.47")
      path().d("M698.18 418.91H698.65")
    }
    .class(stringIsEmpty(`class`) ? "message-square-more-icon-view" : "message-square-more-icon-view \(`class`)")
    .style { width(iconSize) }
    .viewBox(0, 0, 1024, 977.45)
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
