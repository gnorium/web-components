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
        path().d(M(211.383, 277.218), L(422.755, 65.835), L(634.137, 277.218))
        path().d(M(422.755, 65.835), L(422.755, 525.383), A(178.46, 178.46, 0, false, true, 370.471, 653.52), L(32.923, 991.078))
        path().d(M(812.597, 991.078), L(523.698, 702.168))
      }
      .class(stringIsEmpty(`class`) ? "merge-icon-view" : "merge-icon-view \(`class`)")
      .style { height(iconSize) }
      .viewBox(0, 0, 845.53, 1024)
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
