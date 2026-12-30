import CSSBuilder
import CSSOMBuilder
import DOMBuilder
import EmbeddedSwiftUtilities
import HTMLBuilder
import SVGBuilder
import WebTypes

/// Lucide's `funnel` (ISC; THIRD_PARTY_NOTICES.md): Filter bar's Apply mark.
/// Carried flat into the house box (1024 long edge, `93.09` stroke, butt caps
/// and miter joins, tight to the box).
/// SERVER + CLIENT: client code renders it too.
public struct FunnelIconView: HTMLContent {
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
      path().d(M(89.905, 46.55), L(934.095, 46.55), L(605.09, 512), L(605.09, 933), L(418.91, 840), L(418.91, 512), Z())
    }
    .class(stringIsEmpty(`class`) ? "funnel-icon-view" : "funnel-icon-view \(`class`)")
    .style { width(iconSize) }
    .viewBox(0, 0, 1024, 1009)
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

  public enum FunnelIconFactory {
    public static func createElement(
      size: CSS.Length,
      class: String = ""
    ) -> DOM.Element {
      let view = FunnelIconView(size: size, class: `class`)
      return renderDetachedElement(view.render(), in: .span)
    }
  }
#endif
