#if SERVER
  import CSSBuilder
  import CSSOMBuilder
  import DesignTokens
  import DOMBuilder
  import EmbeddedSwiftUtilities
  import HTMLBuilder
  import SVGBuilder
  import WebTypes

  /// Lucide's `quote` (ISC; THIRD_PARTY_NOTICES.md): Lucide's `quote` (ISC;
  /// THIRD_PARTY_NOTICES.md). Lucide's own geometry (lucide-static 1.60.0),
  /// carried flat into the house box: the long edge 1024, the house stroke
  /// (`iconStrokeWidth`), butt caps and miter joins, tight to the box (user,
  /// 2026-10-26).
  public struct QuoteIconView: HTMLContent {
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
        path().d(M(718.87, 46.55), A(103.43, 103.43, 0, false, false, 615.43, 149.98), L(615.43, 460.28), A(103.43, 103.43, 0, false, false, 718.87, 563.72), A(51.72, 51.72, 0, false, true, 770.59, 615.43), L(770.59, 667.15), A(103.43, 103.43, 0, false, true, 667.15, 770.59), A(51.72, 51.72, 0, false, false, 615.43, 822.3), L(615.43, 925.74), A(51.72, 51.72, 0, false, false, 667.15, 977.45), A(310.3, 310.3, 0, false, false, 977.45, 667.15), L(977.45, 149.98), A(103.43, 103.43, 0, false, false, 874.02, 46.55), Z())
        path().d(M(149.98, 46.55), A(103.43, 103.43, 0, false, false, 46.55, 149.98), L(46.55, 460.28), A(103.43, 103.43, 0, false, false, 149.98, 563.72), A(51.72, 51.72, 0, false, true, 201.7, 615.43), L(201.7, 667.15), A(103.43, 103.43, 0, false, true, 98.26, 770.59), A(51.72, 51.72, 0, false, false, 46.55, 822.3), L(46.55, 925.74), A(51.72, 51.72, 0, false, false, 98.26, 977.45), A(310.3, 310.3, 0, false, false, 408.57, 667.15), L(408.57, 149.98), A(103.43, 103.43, 0, false, false, 305.13, 46.55), Z())
      }
      .class(stringIsEmpty(`class`) ? "quote-icon-view" : "quote-icon-view \(`class`)")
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
