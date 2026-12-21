#if SERVER
  import CSSBuilder
  import CSSOMBuilder
  import DesignTokens
  import DOMBuilder
  import EmbeddedSwiftUtilities
  import HTMLBuilder
  import SVGBuilder
  import WebTypes

  /// Lucide's `list` (ISC; THIRD_PARTY_NOTICES.md): Lucide's `list` (ISC;
  /// THIRD_PARTY_NOTICES.md). Lucide's own geometry (lucide-static 1.60.0),
  /// carried flat into the house box: the long edge 1024, the house stroke
  /// (`iconStrokeWidth`), butt caps and miter joins, tight to the box (user,
  /// 2026-10-26).
  public struct ListIconView: HTMLContent {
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
        path().d(M(0.67, 47.37), H(98.06))
        path().d(M(0.67, 426.12), H(98.06))
        path().d(M(0.67, 804.87), H(98.06))
        path().d(M(319.63, 47.37), L(1023.03, 47.37))
        path().d(M(319.63, 426.12), L(1023.03, 426.12))
        path().d(M(319.63, 804.87), L(1023.03, 804.87))
      }
      .class(stringIsEmpty(`class`) ? "list-icon-view" : "list-icon-view \(`class`)")
      .style { width(iconSize) }
      .viewBox(0, 0, 1024, 852)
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
