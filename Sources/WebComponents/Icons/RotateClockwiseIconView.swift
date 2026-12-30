#if SERVER
  import CSSBuilder
  import CSSOMBuilder
  import DesignTokens
  import DOMBuilder
  import EmbeddedSwiftUtilities
  import HTMLBuilder
  import SVGBuilder
  import WebTypes

  /// Lucide's `rotate-cw` (ISC; THIRD_PARTY_NOTICES.md): Circular reload /
  /// rerun mark. Lucide's own geometry (lucide-static 1.60.0), carried flat
  /// into the house box: the long edge 1024, the house stroke
  /// (`iconStrokeWidth`), butt caps and miter joins, tight to the box (user,
  /// 2026-10-26).
  public struct RotateClockwiseIconView: HTMLContent {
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
        path().d(M(977.45, 465.455), L(977.45, 512), A(465.45, 465.45, 0, true, true, 512, 46.55), C(642.33, 46.55, 766.97, 98.26, 860.57, 188.25), L(977.45, 305.13))
        path().d(M(977.45, 0.005), L(977.45, 305.13), L(672.325, 305.13))
      }
      .class(stringIsEmpty(`class`) ? "rotate-clockwise-icon-view" : "rotate-clockwise-icon-view \(`class`)")
      .style { height(iconSize) }
      .viewBox(0, 0, 1024, 1024)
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
