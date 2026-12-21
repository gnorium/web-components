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
/// the house stroke (`iconStrokeWidth`), round caps and joins, tight to the box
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
      path().d(
        M(830.37, 523.64), L(910.43, 444.04), L(909.5, 444.04),
        A(232.91, 232.91, 0, 0, 0, 903.91, 114.97), A(233.01, 233.01, 0, 0, 0, 580.42, 114.97),
        L(500.36, 194.56))
      path().d(
        M(194.09, 500.36), L(114.5, 579.96), A(232.91, 232.91, 0, 0, 0, 120.09, 909.03),
        A(233.01, 233.01, 0, 0, 0, 443.58, 909.03), L(523.17, 829.44))
      path().d(M(325.82, 46.55), L(325.82, 186.18))
      path().d(M(46.55, 325.82), L(186.18, 325.82))
      path().d(M(698.18, 837.82), L(698.18, 977.45))
      path().d(M(837.82, 698.18), L(977.45, 698.18))
    }
    .class(stringIsEmpty(`class`) ? "unlink-icon-view" : "unlink-icon-view \(`class`)")
    .style { height(iconSize) }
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
