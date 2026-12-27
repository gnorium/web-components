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
        path().d(M(47.06, 1024.63), L(47.06, 159.51), A(48.07, 48.07, 0, false, true, 66.27, 121.06), A(288.37, 288.37, 0, false, true, 239.3, 63.39), C(383.49, 63.39, 479.61, 159.51, 591.75, 159.51), A(48.07, 48.07, 0, false, true, 816.05, 159.51), L(816.05, 640.13), A(48.07, 48.07, 0, false, true, 796.82, 678.59), A(288.37, 288.37, 0, false, true, 623.8, 736.26), C(479.61, 736.26, 383.49, 640.13, 239.3, 640.13), A(288.37, 288.37, 0, false, false, 47.06, 713.57))
      }
      .class(stringIsEmpty(`class`) ? "flag-icon-view" : "flag-icon-view \(`class`)")
      .style { height(iconSize) }
      .viewBox(0, 0, 863, 1024)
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
