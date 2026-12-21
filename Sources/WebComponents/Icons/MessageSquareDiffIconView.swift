import CSSBuilder
import CSSOMBuilder
import DOMBuilder
import EmbeddedSwiftUtilities
import HTMLBuilder
import SVGBuilder
import WebTypes

/// Lucide's `message-square-diff` (ISC; THIRD_PARTY_NOTICES.md): Revise: a
/// change put to the thread, read as what it adds and takes away; an action
/// button's verb mark (user, 2026-11-13: the feather read as the pencil of
/// Submit Amendment does). Lucide's own geometry, carried flat into the
/// house box: the long edge 1024, the house stroke (`iconStrokeWidth`), round
/// caps and joins, tight to the box (user, 2026-10-26). SERVER + CLIENT:
/// client code renders it too.
public struct MessageSquareDiffIconView: HTMLContent {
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
        M(977.45, 698.18), A(93.09, 93.09, 0, 0, 1, 884.36, 791.27), L(271.27, 791.27),
        A(93.09, 93.09, 0, 0, 0, 205.45, 818.55), L(102.96, 921.04),
        A(33.05, 33.05, 0, 0, 1, 46.55, 897.68), L(46.55, 139.64),
        A(93.09, 93.09, 0, 0, 1, 139.64, 46.55), L(884.36, 46.55),
        A(93.09, 93.09, 0, 0, 1, 977.45, 139.64), Z())
      path().d(M(418.91, 605.09), L(605.09, 605.09))
      path().d(M(418.91, 325.82), L(605.09, 325.82))
      path().d(M(512, 232.73), L(512, 418.91))
    }
    .class(stringIsEmpty(`class`) ? "message-square-diff-icon-view" : "message-square-diff-icon-view \(`class`)")
    .style { width(iconSize) }
    .viewBox(0, 0, 1024, 977.26)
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

  public enum MessageSquareDiffIconFactory {
    public static func createElement(
      size: CSS.Length,
      class: String = ""
    ) -> DOM.Element {
      let view = MessageSquareDiffIconView(size: size, class: `class`)
      return renderDetachedElement(view.render(), in: .span)
    }
  }
#endif
