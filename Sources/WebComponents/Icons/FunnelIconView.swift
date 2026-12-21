import CSSBuilder
import CSSOMBuilder
import DOMBuilder
import EmbeddedSwiftUtilities
import HTMLBuilder
import SVGBuilder
import WebTypes

/// Lucide's `funnel` (ISC; THIRD_PARTY_NOTICES.md): Filter bar's Apply mark.
/// Carried flat into the house box (1024 long edge, `93.09` stroke, round caps
/// and joins, tight to the box).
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
      path().d(
        M(418.94, 837.93), A(46.55, 46.55, 0, 0, 0, 444.69, 879.59), L(537.79, 926.14),
        A(46.55, 46.55, 0, 0, 0, 605.15, 884.48), L(605.15, 558.62),
        A(93.1, 93.1, 0, 0, 1, 629.22, 496.19), L(965.46, 124.29),
        A(46.55, 46.55, 0, 0, 0, 931.01, 46.55), L(93.08, 46.55),
        A(46.55, 46.55, 0, 0, 0, 58.54, 124.29), L(394.88, 496.19),
        A(93.1, 93.1, 0, 0, 1, 418.94, 558.62), Z())
    }
    .class(stringIsEmpty(`class`) ? "funnel-icon-view" : "funnel-icon-view \(`class`)")
    .style { width(iconSize) }
    .viewBox(0, 0, 1024, 977.57)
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
