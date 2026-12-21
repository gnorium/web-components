#if SERVER
  import CSSBuilder
  import CSSOMBuilder
  import DesignTokens
  import DOMBuilder
  import EmbeddedSwiftUtilities
  import HTMLBuilder
  import SVGBuilder
  import WebTypes

  /// Lucide's `bookmark` (ISC; THIRD_PARTY_NOTICES.md): Lucide's `bookmark`
  /// (ISC; THIRD_PARTY_NOTICES.md). Lucide's own geometry (lucide-static
  /// 1.60.0), carried flat into the house box: the long edge 1024, the house
  /// stroke (`iconStrokeWidth`), butt caps and miter joins, tight to the box (user,
  /// 2026-10-26).
  public struct BookmarkIconView: HTMLContent {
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
        path().d(M(621.62, 47.45), L(717.33, 47.45), L(717.34, 861.02), L(717.3, 943.43), L(429.81, 779.19), L(382.33, 752.07), L(118.93, 902.56), L(47.38, 943.43), L(47.34, 143.16), L(47.35, 47.46), Z())
      }
      .class(stringIsEmpty(`class`) ? "bookmark-icon-view" : "bookmark-icon-view \(`class`)")
      .style { height(iconSize) }
      .viewBox(0, 0, 764, 1024)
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
