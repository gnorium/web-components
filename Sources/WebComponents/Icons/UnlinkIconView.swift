import CSSBuilder
import CSSOMBuilder
import DOMBuilder
import EmbeddedSwiftUtilities
import HTMLBuilder
import SVGBuilder
import WebTypes

/// Lucide's `unlink` (ISC; THIRD_PARTY_NOTICES.md): Disconnect: end a link to
/// an outside account; an action button's verb mark. Lucide's own geometry
/// (lucide-static 1.60.0), carried flat into the house box: the long edge 1024,
/// the house stroke (`iconStrokeWidth`), butt caps and miter joins, tight to the box
/// (user, 2026-10-26). SERVER + CLIENT: client code renders it too.
public struct UnlinkIconView: HTMLContent {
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
      path().d(M(797.366, 556.459), L(910.379, 444.037), L(909.492, 444.037), A(232.907, 232.907, 0, false, false, 903.9, 114.977), A(233.007, 233.007, 0, false, false, 580.422, 114.977), L(467.346, 227.376))
      path().d(M(227.005, 467.443), L(114.508, 579.953), A(232.907, 232.907, 0, false, false, 120.09, 909.023), A(233.007, 233.007, 0, false, false, 443.578, 909.023), L(556.075, 796.513))
      path().d(M(325.824, 0.01), L(325.824, 232.725))
      path().d(M(0.01, 325.814), L(232.725, 325.814))
      path().d(M(698.176, 791.266), L(698.176, 1023.98))
      path().d(M(791.266, 698.176), L(1023.99, 698.176))
    }
    .class(stringIsEmpty(`class`) ? "unlink-icon-view" : "unlink-icon-view \(`class`)")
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

#if CLIENT
  import WebAPIs

  public enum UnlinkIconFactory {
    public static func createElement(
      size: CSS.Length,
      class: String = ""
    ) -> DOM.Element {
      let view = UnlinkIconView(size: size, class: `class`)
      return renderDetachedElement(view.render(), in: .span)
    }
  }
#endif
