import CSSBuilder
import CSSOMBuilder
import DOMBuilder
import EmbeddedSwiftUtilities
import HTMLBuilder
import SVGBuilder
import WebTypes

/// Lucide's `send` (ISC; THIRD_PARTY_NOTICES.md): Send: deliver a message; an
/// action button's verb mark. Lucide's own geometry (lucide-static 1.60.0),
/// carried flat into the house box: the long edge 1024, the house stroke
/// (`iconStrokeWidth`), round caps and joins, tight to the box (user,
/// 2026-10-26). SERVER + CLIENT: client code renders it too.
public struct SendIconView: HTMLContent {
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
        M(629.96, 962.85), A(23.27, 23.27, 0, 0, 0, 673.57, 961.73), L(976.08, 77.47),
        A(23.08, 23.08, 0, 0, 0, 946.53, 47.92), L(62.27, 350.43),
        A(23.27, 23.27, 0, 0, 0, 61.15, 394.04), L(430.21, 542.03),
        A(93.08, 93.08, 0, 0, 1, 481.97, 593.69), Z())
      path().d(M(970.54, 53.5), L(461.39, 562.61))
    }
    .class(stringIsEmpty(`class`) ? "send-icon-view" : "send-icon-view \(`class`)")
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

  public enum SendIconFactory {
    public static func createElement(
      size: CSS.Length,
      class: String = ""
    ) -> DOM.Element {
      let view = SendIconView(size: size, class: `class`)
      return renderDetachedElement(view.render(), in: .span)
    }
  }
#endif
