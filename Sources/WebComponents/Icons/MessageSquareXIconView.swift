import CSSBuilder
import CSSOMBuilder
import DOMBuilder
import EmbeddedSwiftUtilities
import HTMLBuilder
import SVGBuilder
import WebTypes

/// Lucide's `message-square-x` (ISC; THIRD_PARTY_NOTICES.md): Dismiss: set
/// aside a call without committing it; an action button's verb mark (user,
/// 2026-12-23: the gavel read as a neutral judgment/paintbrush rather than
/// dismissing a call). Lucide's own geometry, carried flat into the house box:
/// the long edge 1024, the house stroke (`iconStrokeWidth`), butt caps and
/// miter joins, tight to the box (user, 2026-10-26). SERVER + CLIENT: client
/// code renders it too.
public struct MessageSquareXIconView: HTMLContent {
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
      path().d(M(587.13, 284.98), L(371.13, 500.98))
      path().d(M(371.13, 284.98), L(587.13, 500.98))
    }
    .class(stringIsEmpty(`class`) ? "message-square-x-icon-view" : "message-square-x-icon-view \(`class`)")
    .style { height(iconSize) }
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

#if CLIENT
  import WebAPIs

  public enum MessageSquareXIconFactory {
    public static func createElement(
      size: CSS.Length,
      class: String = ""
    ) -> DOM.Element {
      let view = MessageSquareXIconView(size: size, class: `class`)
      return renderDetachedElement(view.render(), in: .span)
    }
  }
#endif
