#if SERVER
  import CSSBuilder
  import CSSOMBuilder
  import DOMBuilder
  import EmbeddedSwiftUtilities
  import HTMLBuilder
  import SVGBuilder
  import WebTypes

  /// Lucide's `route` (ISC; THIRD_PARTY_NOTICES.md): Lifetimes link mark.
  public struct RouteIconView: HTMLContent {
    let iconSize: CSS.Length
    let `class`: String

    public init(size: CSS.Length, class: String = "") {
      self.iconSize = size
      self.class = `class`
    }

    public func build() -> DOM.Node {
      svg {
        path().d(M(325.82, 837.82), H(721.45), A(162.91, 162.91, 0, false, false, 721.45, 512), H(209.47), A(162.91, 162.91, 0, false, true, 209.47, 186.18), H(605.09))
        circle().cx(186.18).cy(837.82).r(139.63)
        circle().cx(744.73).cy(186.18).r(139.63)
      }
      .class(stringIsEmpty(`class`) ? "route-icon-view" : "route-icon-view \(`class`)")
      .style { height(iconSize) }
      .viewBox(0, 0, 931, 1024)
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
#endif
