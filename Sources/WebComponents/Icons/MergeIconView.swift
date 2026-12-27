#if SERVER
  import CSSBuilder
  import CSSOMBuilder
  import DesignTokens
  import DOMBuilder
  import EmbeddedSwiftUtilities
  import HTMLBuilder
  import SVGBuilder
  import WebTypes

  /// Lucide's `merge` (ISC; THIRD_PARTY_NOTICES.md): Lucide's `merge` (ISC;
  /// THIRD_PARTY_NOTICES.md). Lucide's own geometry (lucide-static 1.60.0),
  /// carried flat into the house box: the long edge 1024, the house stroke
  /// (`iconStrokeWidth`), butt caps and miter joins, tight to the box (user,
  /// 2026-10-26).
  public struct MergeIconView: HTMLContent {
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
        path().d(M(218.39, 251.23), L(403.15, 66.46), L(587.92, 251.23))
        path().d(M(403.15, 66.46), L(403.15, 542.23), A(184.76, 184.76, 0, false, true, 349.02, 674.89), L(33.63, 990.29))
        path().d(M(772.68, 990.29), L(541.73, 759.33))
      }
      .class(stringIsEmpty(`class`) ? "merge-icon-view" : "merge-icon-view \(`class`)")
      .style { height(iconSize) }
      .viewBox(0, 0, 806, 1024)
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
