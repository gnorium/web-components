import CSSBuilder
import CSSOMBuilder
import DOMBuilder
import EmbeddedSwiftUtilities
import HTMLBuilder
import SVGBuilder
import WebTypes

/// Lucide's `scroll-text` (ISC; THIRD_PARTY_NOTICES.md): ported, not yet
/// placed. Lucide's own geometry (lucide-static 1.60.0), carried flat into the
/// house box: the long edge 1024, the house stroke (`iconStrokeWidth`), round
/// caps and joins, tight to the box (user, 2026-10-26). SERVER + CLIENT: client
/// code renders it too.
public struct ScrollTextIconView: HTMLContent {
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
      path().d(M(651.64, 465.45), L(418.91, 465.45))
      path().d(M(651.64, 279.27), L(418.91, 279.27))
      path().d(
        M(837.82, 698.18), L(837.82, 139.64), A(93.09, 93.09, 0, 0, 0, 744.73, 46.55), L(139.64, 46.55))
      path().d(
        M(325.82, 884.36), L(884.36, 884.36), A(93.09, 93.09, 0, 0, 0, 977.45, 791.27),
        L(977.45, 744.73), A(46.55, 46.55, 0, 0, 0, 930.91, 698.18), L(465.45, 698.18),
        A(46.55, 46.55, 0, 0, 0, 418.91, 744.73), L(418.91, 791.27),
        A(93.09, 93.09, 0, 1, 1, 232.73, 791.27), L(232.73, 139.64),
        A(93.09, 93.09, 0, 1, 0, 46.55, 139.64), L(46.55, 232.73),
        A(46.55, 46.55, 0, 0, 0, 93.09, 279.27), L(232.73, 279.27))
    }
    .class(stringIsEmpty(`class`) ? "scroll-text-icon-view" : "scroll-text-icon-view \(`class`)")
    .style { width(iconSize) }
    .viewBox(0, 0, 1024, 930.91)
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

#if CLIENT
  import WebAPIs

  public enum ScrollTextIconFactory {
    public static func createElement(
      size: CSS.Length,
      class: String = ""
    ) -> DOM.Element {
      let view = ScrollTextIconView(size: size, class: `class`)
      return renderDetachedElement(view.render(), in: .span)
    }
  }
#endif
