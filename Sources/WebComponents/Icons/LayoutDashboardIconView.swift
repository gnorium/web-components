#if SERVER
  import CSSBuilder
  import CSSOMBuilder
  import DOMBuilder
  import EmbeddedSwiftUtilities
  import HTMLBuilder
  import SVGBuilder
  import WebTypes

  /// Lucide's `layout-dashboard` (ISC; THIRD_PARTY_NOTICES.md): Dashboard link mark.
  public struct LayoutDashboardIconView: HTMLContent {
    let iconSize: CSS.Length
    let `class`: String

    public init(size: CSS.Length, class: String = "") {
      self.iconSize = size
      self.class = `class`
    }

    public func build() -> DOM.Node {
      svg {
        rect().x(46.55).y(46.55).width(362.02).height(465.45)
        rect().x(615.43).y(46.55).width(362.02).height(258.58)
        rect().x(615.43).y(512).width(362.02).height(465.45)
        rect().x(46.55).y(718.87).width(362.02).height(258.58)
      }
      .class(stringIsEmpty(`class`) ? "layout-dashboard-icon-view" : "layout-dashboard-icon-view \(`class`)")
      .style { height(iconSize) }
      .viewBox(0, 0, 1024, 1024)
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
