#if SERVER
  import CSSBuilder
  import CSSOMBuilder
  import DOMBuilder
  import EmbeddedSwiftUtilities
  import HTMLBuilder
  import SVGBuilder
  import WebTypes

  /// Lucide's `database` (ISC; THIRD_PARTY_NOTICES.md): Database link mark.
  public struct DatabaseIconView: HTMLContent {
    let iconSize: CSS.Length
    let `class`: String

    public init(size: CSS.Length, class: String = "") {
      self.iconSize = size
      self.class = `class`
    }

    public func build() -> DOM.Node {
      svg {
        ellipse().cx(465.45).cy(186.18).rx(418.91).ry(139.64)
        path().d(M(46.55, 186.18), L(46.55, 837.82), A(418.9, 139.63, 0, false, false, 884.36, 837.82), L(884.36, 186.18))
        path().d(M(46.55, 512), A(418.9, 139.63, 0, false, false, 884.36, 512))
      }
      .class(stringIsEmpty(`class`) ? "database-icon-view" : "database-icon-view \(`class`)")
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
