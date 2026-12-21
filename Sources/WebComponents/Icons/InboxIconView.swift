import CSSBuilder
import CSSOMBuilder
import DOMBuilder
import EmbeddedSwiftUtilities
import HTMLBuilder
import SVGBuilder
import WebTypes

/// Lucide's `inbox` (ISC; THIRD_PARTY_NOTICES.md): submitted: the object put in
/// the post for a verdict (a status mark, blue). Lucide's own geometry
/// (lucide-static 1.60.0), carried flat into the house box: the long edge 1024,
/// the house stroke (`iconStrokeWidth`), butt caps and miter joins, tight to the box
/// (user, 2026-10-26). SERVER + CLIENT: client code renders it too.
public struct InboxIconView: HTMLContent {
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
      path().d(M(977.45, 418.91), L(698.18, 418.91), L(605.09, 558.55), L(418.91, 558.55), L(325.82, 418.91), L(46.55, 418.91))
      path().d(M(207.13, 98.21), L(46.55, 418.91), L(46.55, 698.18), L(46.55, 791.27), L(884.36, 791.27), L(977.45, 791.27), L(977.45, 418.91), L(816.87, 98.21), L(791.21, 46.58), L(290.44, 46.55), L(232.79, 46.58), Z())
    }
    .class(stringIsEmpty(`class`) ? "inbox-icon-view" : "inbox-icon-view \(`class`)")
    .style { width(iconSize) }
    .viewBox(0, 0, 1024, 838)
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

  public enum InboxIconFactory {
    public static func createElement(
      size: CSS.Length,
      class: String = ""
    ) -> DOM.Element {
      let view = InboxIconView(size: size, class: `class`)
      return renderDetachedElement(view.render(), in: .span)
    }
  }
#endif
