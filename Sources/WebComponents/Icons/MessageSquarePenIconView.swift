import CSSBuilder
import CSSOMBuilder
import DOMBuilder
import EmbeddedSwiftUtilities
import HTMLBuilder
import SVGBuilder
import WebTypes

/// Custom `message-square-pen` composed from Lucide's `message-square-share`
/// bubble and `square-pen` pen (ISC; THIRD_PARTY_NOTICES.md): Sharpen on a
/// pending revision—matching `MessageSquareDiffIconView` (Revise) and
/// `MessageSquareShareIconView` (Suggest) on the exact 959×1024 house box
/// (`iconStrokeWidth`, butt caps, miter joins), with the top-right opening
/// tightened ~1.3 stroke units to compensate for butt caps. SERVER + CLIENT.
public struct MessageSquarePenIconView: HTMLContent {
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
        M(560, 47.38), L(47.13, 47.38), L(47.13, 911.83),
        L(220.1, 739.33), L(912.06, 739.32), L(912.06, 400))
      path().d(
        M(884.24, 209.56), A(95, 95, 0, false, false, 749.88, 75.2),
        L(499.88, 325.2), L(432.06, 527.38), L(634.24, 459.56), Z())
    }
    .class(stringIsEmpty(`class`) ? "message-square-pen-icon-view" : "message-square-pen-icon-view \(`class`)")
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

  public enum MessageSquarePenIconFactory {
    public static func createElement(
      size: CSS.Length,
      class: String = ""
    ) -> DOM.Element {
      let view = MessageSquarePenIconView(size: size, class: `class`)
      return renderDetachedElement(view.render(), in: .span)
    }
  }
#endif
