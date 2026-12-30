#if SERVER
  import CSSBuilder
  import CSSOMBuilder
  import DesignTokens
  import DOMBuilder
  import EmbeddedSwiftUtilities
  import HTMLBuilder
  import SVGBuilder
  import WebTypes

  /// Lucide's `languages` (ISC; THIRD_PARTY_NOTICES.md): Lucide's `languages`
  /// (ISC; THIRD_PARTY_NOTICES.md). Lucide's own geometry (lucide-static
  /// 1.60.0), carried flat into the house box: the long edge 1024, the house
  /// stroke (`iconStrokeWidth`), butt caps and miter joins, tight to the box (user,
  /// 2026-10-26).
  public struct LanguagesIconView: HTMLContent {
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
        path().d(M(150.882, 288.142), L(491.206, 628.454))
        path().d(M(105.145, 628.454), L(412.546, 321.053), L(504.049, 183.795))
        path().d(M(0.01, 183.795), L(642.097, 183.795))
        path().d(M(229.934, 46.555), L(366.408, 46.555))
        path().d(M(982.358, 1003.174), L(732.801, 504.049), L(483.233, 1003.174))
        path().d(M(595.552, 778.547), L(870.041, 778.547))
      }
      .class(stringIsEmpty(`class`) ? "languages-icon-view" : "languages-icon-view \(`class`)")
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
