#if SERVER
  import CSSBuilder
  import CSSOMBuilder
  import DesignTokens
  import DOMBuilder
  import EmbeddedSwiftUtilities
  import HTMLBuilder
  import SVGBuilder
  import WebTypes

  /// Lucide's `message-square` (ISC; THIRD_PARTY_NOTICES.md): Lucide's
  /// `message-square` (ISC; THIRD_PARTY_NOTICES.md). Lucide's own geometry
  /// (lucide-static 1.60.0), carried flat into the house box: the long edge
  /// 1024, the house stroke (`iconStrokeWidth`), butt caps and miter joins, tight to
  /// the box (user, 2026-10-26).
  public struct MessageSquareIconView: HTMLContent {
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
        path().d(M(911.12, 652.18), L(911.12, 738.58), L(255.7, 738.58), L(219.91, 738.59), L(99.49, 859.02), L(47.18, 911.28), L(47.13, 133.79), L(47.13, 47.39), L(824.72, 47.39), L(911.12, 47.39), Z())
      }
      .class(stringIsEmpty(`class`) ? "message-square-icon-view" : "message-square-icon-view \(`class`)")
      .style { height(iconSize) }
      .viewBox(0, 0, 958, 1024)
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
