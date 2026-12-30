#if SERVER
  import CSSBuilder
  import CSSOMBuilder
  import DesignTokens
  import DOMBuilder
  import EmbeddedSwiftUtilities
  import HTMLBuilder
  import SVGBuilder
  import WebTypes

  /// Lucide's `settings` (ISC; THIRD_PARTY_NOTICES.md): Lucide's `settings`
  /// (ISC; THIRD_PARTY_NOTICES.md). Lucide's own geometry (lucide-static
  /// 1.60.0), carried flat into the house box: the long edge 1024, the house
  /// stroke (`iconStrokeWidth`), butt caps and miter joins, tight to the box (user,
  /// 2026-10-26).
  public struct SettingsIconView: HTMLContent {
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
        path().d(M(355.58, 145.38), A(109.1, 109.1, 0, false, true, 572.81, 145.38), A(109.1, 109.1, 0, false, false, 727.56, 234.65), A(109.1, 109.1, 0, false, true, 836.19, 422.69), A(109.1, 109.1, 0, false, false, 836.19, 601.31), A(109.1, 109.1, 0, false, true, 727.56, 789.35), A(109.1, 109.1, 0, false, false, 572.81, 878.62), A(109.1, 109.1, 0, false, true, 355.58, 878.62), A(109.1, 109.1, 0, false, false, 200.78, 789.35), A(109.1, 109.1, 0, false, true, 92.15, 601.31), A(109.1, 109.1, 0, false, false, 92.15, 422.69), A(109.1, 109.1, 0, false, true, 200.74, 234.65), A(109.1, 109.1, 0, false, false, 355.49, 145.38))
        circle().cx(464.17).cy(512.02).r(139.88)
      }
      .class(stringIsEmpty(`class`) ? "settings-icon-view" : "settings-icon-view \(`class`)")
      .style { height(iconSize) }
      .viewBox(0, 0, 929, 1024)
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
