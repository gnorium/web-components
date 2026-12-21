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
  /// stroke (`iconStrokeWidth`), butt caps and miter joins, tight to the box (user,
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
        path().d(M(512, 621.15), L(512, 0.55))
        path().d(M(977.45, 621.15), L(977.45, 828.02), L(977.45, 931.45), L(149.98, 931.45), L(46.55, 931.45), L(46.55, 621.15))
        path().d(M(253.41, 362.57), L(512, 621.15), L(770.59, 362.57))
      }
      .class(stringIsEmpty(`class`) ? "download-icon-view" : "download-icon-view \(`class`)")
      .style { height(iconSize) }
      .viewBox(0, 0, 1024, 978)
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
