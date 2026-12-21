#if SERVER
  import CSSBuilder
  import CSSOMBuilder
  import DesignTokens
  import DOMBuilder
  import EmbeddedSwiftUtilities
  import HTMLBuilder
  import SVGBuilder
  import WebTypes

  /// Lucide's `arrow-left-right` (ISC; THIRD_PARTY_NOTICES.md): Two opposite
  /// arrows, each a shaft with a head of two arms at 45°, the tails extended so
  /// the pair fills a square. Lucide's own geometry (lucide-static 1.60.0),
  /// carried flat into the house box: the long edge 1024, the house stroke
  /// (`iconStrokeWidth`), butt caps and miter joins, tight to the box (user,
  /// 2026-10-26).
  public struct ArrowLeftRightIconView: HTMLContent {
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
        path().d(M(279.1, 33.45), L(66.42, 246.13), L(279.1, 458.82))
        path().d(M(66.42, 246.13), L(917.17, 246.13))
        path().d(M(704.48, 990.55), L(917.17, 777.87), L(704.48, 565.18))
        path().d(M(917.17, 777.87), L(66.42, 777.87))
      }
      .class(stringIsEmpty(`class`) ? "arrow-left-right-icon-view" : "arrow-left-right-icon-view \(`class`)")
      .style { height(iconSize) }
      .viewBox(0, 0, 983, 1024)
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
