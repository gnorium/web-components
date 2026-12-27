#if SERVER
  import HTMLBuilder
  import SVGBuilder
  import CSSBuilder
  import CSSOMBuilder
  import DesignTokens
  import DOMBuilder
  import EmbeddedSwiftUtilities
  import WebTypes

  /// Lucide's `globe` (ISC; THIRD_PARTY_NOTICES.md): Lucide's `globe` (ISC;
  /// THIRD_PARTY_NOTICES.md). Lucide's own geometry (lucide-static 1.60.0),
  /// carried flat into the house box: the long edge 1024, the house stroke
  /// (`iconStrokeWidth`), butt caps and miter joins, tight to the box (user,
  /// 2026-10-26).
  public struct GlobeIconView: HTMLContent {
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
        circle().cx(501.71).cy(501.74).r(454.97)
        path().d(M(501.71, 46.76), A(659.72, 659.72, 0, false, false, 501.71, 956.71), A(659.72, 659.72, 0, false, false, 501.71, 46.76))
        path().d(M(46.74, 501.74), L(956.69, 501.74))
      }
      .class(stringIsEmpty(`class`) ? "globe-icon-view" : "globe-icon-view \(`class`)")
      .style { height(iconSize) }
      .viewBox(0, 0, 1004, 1024)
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
