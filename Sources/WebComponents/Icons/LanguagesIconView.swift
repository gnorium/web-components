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
        path().d(M(143.99, 333.63), L(430.81, 620.44))
        path().d(M(96.2, 620.44), L(383.01, 333.63), L(478.62, 190.21))
        path().d(M(0.59, 190.21), L(574.23, 190.21))
        path().d(M(239.6, 46.81), L(287.41, 46.81))
        path().d(M(956.65, 1002.87), L(717.64, 524.84), L(478.62, 1002.87))
        path().d(M(574.23, 811.66), L(861.04, 811.66))
      }
      .class(stringIsEmpty(`class`) ? "languages-icon-view" : "languages-icon-view \(`class`)")
      .style { height(iconSize) }
      .viewBox(0, 0, 999, 1024)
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
