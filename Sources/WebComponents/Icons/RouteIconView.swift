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
        path().d("M325.82 837.82H721.45A162.91 162.91 0 0 0 721.45 512H209.45A162.91 162.91 0 0 1 209.45 186.18H605.09")
        circle().cx(186.18).cy(837.82).r(139.64)
        circle().cx(744.73).cy(186.18).r(139.64)
      }
      .class(stringIsEmpty(`class`) ? "route-icon-view" : "route-icon-view \(`class`)")
      .style { height(iconSize) }
      .viewBox(0, 0, 930.91, 1024)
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
#endif
