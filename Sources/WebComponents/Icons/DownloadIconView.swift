#if SERVER
  import CSSBuilder
  import CSSOMBuilder
  import DesignTokens
  import DOMBuilder
  import EmbeddedSwiftUtilities
  import HTMLBuilder
  import SVGBuilder
  import WebTypes

  /// Lucide's `download` (ISC; THIRD_PARTY_NOTICES.md): Lucide's `download`
  /// (ISC; THIRD_PARTY_NOTICES.md). Lucide's own geometry (lucide-static
  /// 1.60.0), carried flat into the house box: the long edge 1024, the house
  /// stroke (`iconStrokeWidth`), round caps and joins, tight to the box (user,
  /// 2026-10-26).
  public struct DownloadIconView: HTMLContent {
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
        path().d(M(512, 667.15), L(512, 46.55))
        path().d(
          M(977.45, 667.15), L(977.45, 874.02), A(103.43, 103.43, 0, 0, 1, 874.02, 977.45),
          L(149.98, 977.45), A(103.43, 103.43, 0, 0, 1, 46.55, 874.02), L(46.55, 667.15))
        path().d(M(253.41, 408.57), L(512, 667.15), L(770.59, 408.57))
      }
      .class(stringIsEmpty(`class`) ? "download-icon-view" : "download-icon-view \(`class`)")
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
