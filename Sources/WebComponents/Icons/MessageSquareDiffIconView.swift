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
      path().d(M(911.12, 652.18), L(911.12, 738.58), L(255.7, 738.58), L(219.91, 738.59), L(99.49, 859.02), L(47.18, 911.28), L(47.13, 133.79), L(47.13, 47.39), L(824.72, 47.39), L(911.12, 47.39), Z())
      path().d(M(346.18, 565.78), L(612.08, 565.78))
      path().d(M(346.18, 306.58), L(612.08, 306.58))
      path().d(M(479.13, 173.63), L(479.13, 439.53))
    }
    .class(stringIsEmpty(`class`) ? "message-square-diff-icon-view" : "message-square-diff-icon-view \(`class`)")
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
