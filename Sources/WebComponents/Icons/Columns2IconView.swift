#if SERVER
  import CSSBuilder
  import DOMBuilder
  import EmbeddedSwiftUtilities
  import HTMLBuilder
  import SVGBuilder
  import WebTypes

  /// Lucide's `columns-2` (ISC; THIRD_PARTY_NOTICES.md): split diff view toggle.
  /// Flat house box (1024), butt caps and miter joins, matching `PanelLeftIconView`.
  public struct Columns2IconView: HTMLContent {
    let iconSize: CSS.Length
    let `class`: String

    public init(size: CSS.Length, class: String = "") {
      self.iconSize = size
      self.class = `class`
    }

    public func build() -> DOM.Node {
      svg {
        rect().x(46.55).y(46.55).width(930.91).height(930.91)
        path().d(M(512, 46.55), L(512, 977.45))
      }
      .class(stringIsEmpty(`class`) ? "columns2-icon-view" : "columns2-icon-view \(`class`)")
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
