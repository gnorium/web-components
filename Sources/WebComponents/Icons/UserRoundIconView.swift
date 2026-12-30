#if SERVER
  import CSSBuilder
  import CSSOMBuilder
  import DesignTokens
  import DOMBuilder
  import EmbeddedSwiftUtilities
  import HTMLBuilder
  import SVGBuilder
  import WebTypes

  /// Lucide's `user-round` (ISC; THIRD_PARTY_NOTICES.md): Lucide's `user-round`
  /// (ISC; THIRD_PARTY_NOTICES.md). Lucide's own geometry (lucide-static
  /// 1.60.0), carried flat into the house box: the long edge 1024, the house
  /// stroke (`iconStrokeWidth`), butt caps and miter joins, tight to the box (user,
  /// 2026-10-26).
  public struct UserRoundIconView: HTMLContent {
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
        circle().cx(460.28).cy(305.138).r(258.583)
        path().d(M(874.014, 1023.99), L(874.014, 977.445), A(413.725, 413.725, 0, false, false, 46.555, 977.445), L(46.555, 1023.99))
      }
      .class(stringIsEmpty(`class`) ? "user-round-icon-view" : "user-round-icon-view \(`class`)")
      .style { height(iconSize) }
      .viewBox(0, 0, 920.58, 1024)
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
