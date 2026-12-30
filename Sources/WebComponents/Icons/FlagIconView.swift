#if SERVER
  import CSSBuilder
  import CSSOMBuilder
  import DesignTokens
  import DOMBuilder
  import EmbeddedSwiftUtilities
  import HTMLBuilder
  import SVGBuilder
  import WebTypes

  /// Lucide's `flag` (ISC; THIRD_PARTY_NOTICES.md): Lucide's `flag` (ISC;
  /// THIRD_PARTY_NOTICES.md). Lucide's own geometry (lucide-static 1.60.0),
  /// carried flat into the house box: the long edge 1024, the house stroke
  /// (`iconStrokeWidth`), butt caps and miter joins, tight to the box (user,
  /// 2026-10-26).
  public struct FlagIconView: HTMLContent {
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
        path().d(M(46.555, 1023.99), L(46.555, 153.383), A(45.789, 45.789, 0, false, true, 64.853, 116.757), A(274.684, 274.684, 0, false, true, 229.672, 61.824), C(367.018, 61.824, 458.577, 153.383, 565.395, 153.383), A(45.789, 45.789, 0, false, true, 779.05, 153.383), L(779.05, 611.193), A(45.789, 45.789, 0, false, true, 760.732, 647.828), A(274.684, 274.684, 0, false, true, 595.924, 702.761), C(458.577, 702.761, 367.018, 611.193, 229.672, 611.193), A(274.684, 274.684, 0, false, false, 46.555, 681.148))
      }
      .class(stringIsEmpty(`class`) ? "flag-icon-view" : "flag-icon-view \(`class`)")
      .style { height(iconSize) }
      .viewBox(0, 0, 825.62, 1024)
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
