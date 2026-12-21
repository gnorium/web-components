#if SERVER
  import CSSBuilder
  import CSSOMBuilder
  import DesignTokens
  import DOMBuilder
  import EmbeddedSwiftUtilities
  import HTMLBuilder
  import SVGBuilder
  import WebTypes

  /// Lucide's `square-arrow-out-up-right` (ISC; THIRD_PARTY_NOTICES.md):
  /// Lucide's `square-arrow-out-up-right` (ISC; THIRD_PARTY_NOTICES.md).
  /// Lucide's own geometry (lucide-static 1.60.0), carried flat into the house
  /// box: the long edge 1024, the house stroke (`iconStrokeWidth`), round caps
  /// and joins, tight to the box (user, 2026-10-26).
  public struct SquareArrowOutUpRightIconView: HTMLContent {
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
        path().d(
          M(977.45, 563.72), L(977.45, 874.02), A(103.43, 103.43, 0, 0, 1, 874.02, 977.45),
          L(149.98, 977.45), A(103.43, 103.43, 0, 0, 1, 46.55, 874.02), L(46.55, 149.98),
          A(103.43, 103.43, 0, 0, 1, 149.98, 46.55), L(460.28, 46.55))
        path().d(M(977.45, 46.55), L(512, 512))
        path().d(M(667.15, 46.55), L(977.45, 46.55), L(977.45, 356.85))
      }
      .class(stringIsEmpty(`class`) ? "square-arrow-out-up-right-icon-view" : "square-arrow-out-up-right-icon-view \(`class`)")
      .style { height(iconSize) }
      .viewBox(0, 0, 1024, 1024)
      .xmlns("http://www.w3.org/2000/svg")
      .fill(.none)
      .stroke(.currentColor)
      .strokeWidth(93.09)
      .strokeLinecap(.round)
      .strokeLinejoin(.round)
      .ariaHidden(true)
      .build()
    }
  }
#endif
