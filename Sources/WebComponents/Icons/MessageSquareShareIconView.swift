import CSSBuilder
import CSSOMBuilder
import DOMBuilder
import EmbeddedSwiftUtilities
import HTMLBuilder
import SVGBuilder
import WebTypes

/// Lucide's `message-square-share` (ISC; THIRD_PARTY_NOTICES.md): Suggest: a
/// revision put to the thread, the bubble Revise wears with its arrow out
/// (user, 2026-11-13). Lucide's own geometry (lucide-static 1.60.0), carried
/// flat into the house box: the long edge 1024, the house stroke
/// (`iconStrokeWidth`), butt caps and miter joins, tight to the box (user,
/// 2026-10-26). SERVER + CLIENT: client code renders it too.
public struct MessageSquareShareIconView: HTMLContent {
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
      path().d(M(526.135, 47.38), L(133.62, 47.38), L(47.13, 47.38), L(47.13, 838.19), L(47.17, 911.83), L(194.77, 764.67), L(220.1, 739.33), L(825.57, 739.32), L(912.06, 739.32), L(912.06, 433.295))
      path().d(M(606.035, 47.38), L(912.06, 47.38), L(912.06, 353.405))
      path().d(M(619.668, 339.772), L(912.06, 47.38))
    }
    .class(stringIsEmpty(`class`) ? "message-square-share-icon-view" : "message-square-share-icon-view \(`class`)")
    .style { height(iconSize) }
    .viewBox(0, 0, 959, 1024)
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

  public enum MessageSquareShareIconFactory {
    public static func createElement(
      size: CSS.Length,
      class: String = ""
    ) -> DOM.Element {
      let view = MessageSquareShareIconView(size: size, class: `class`)
      return renderDetachedElement(view.render(), in: .span)
    }
  }
#endif
