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
      path().d(M(830.88, 522.17), L(911.19, 442.32), L(910.26, 442.32), A(233.65, 233.65, 0, false, false, 904.65, 112.21), A(233.75, 233.75, 0, false, false, 580.14, 112.21), L(499.82, 192.05))
      path().d(M(192.58, 498.82), L(112.74, 578.67), A(233.65, 233.65, 0, false, false, 118.34, 908.79), A(233.75, 233.75, 0, false, false, 442.86, 908.79), L(522.7, 828.94))
      path().d(M(324.73, 43.57), L(324.73, 183.64))
      path().d(M(44.57, 323.72), L(184.64, 323.72))
      path().d(M(698.27, 837.35), L(698.27, 977.42))
      path().d(M(838.35, 697.27), L(978.43, 697.27))
    }
    .class(stringIsEmpty(`class`) ? "unlink-icon-view" : "unlink-icon-view \(`class`)")
    .style { width(iconSize) }
    .viewBox(0, 0, 1024, 1021)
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
