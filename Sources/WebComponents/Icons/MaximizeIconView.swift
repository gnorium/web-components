#if SERVER
  import CSSBuilder
  import DOMBuilder
  import EmbeddedSwiftUtilities
  import HTMLBuilder
  import SVGBuilder
  import WebTypes

  /// Lucide's `maximize` (ISC; THIRD_PARTY_NOTICES.md): Lucide's `maximize`
  /// (ISC; THIRD_PARTY_NOTICES.md), to go full screen. Lucide's own geometry
  /// (lucide-static 1.60.0), carried flat into the house box: the long edge
  /// 1024, the house stroke (`iconStrokeWidth`), butt caps and miter joins, tight to
  /// the box (user, 2026-10-26).
  public struct MaximizeIconView: HTMLContent {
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
        path().d(M(351.675, 46.55), L(149.98, 46.55), L(46.55, 46.55), L(46.55, 351.675))
        path().d(M(977.45, 351.675), L(977.45, 149.98), L(977.45, 46.55), L(672.325, 46.55))
        path().d(M(46.55, 672.325), L(46.55, 874.02), L(46.55, 977.45), L(351.675, 977.45))
        path().d(M(672.325, 977.45), L(874.02, 977.45), L(977.45, 977.45), L(977.45, 672.325))
      }
      .class(stringIsEmpty(`class`) ? "maximize-icon-view" : "maximize-icon-view \(`class`)")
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
