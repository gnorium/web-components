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
        path().d(M(0.01, 46.555), H(93.12))
        path().d(M(0.01, 408.662), H(93.12))
        path().d(M(0.01, 770.769), H(93.12))
        path().d(M(258.409, 46.555), L(1023.99, 46.555))
        path().d(M(258.409, 408.662), L(1023.99, 408.662))
        path().d(M(258.409, 770.769), L(1023.99, 770.769))
      }
      .class(stringIsEmpty(`class`) ? "list-icon-view" : "list-icon-view \(`class`)")
      .style { width(iconSize) }
      .viewBox(0, 0, 1024, 817.34)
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
