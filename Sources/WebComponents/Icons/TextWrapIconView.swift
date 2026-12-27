#if SERVER
  import CSSBuilder
  import DOMBuilder
  import EmbeddedSwiftUtilities
  import HTMLBuilder
  import SVGBuilder
  import WebTypes

  /// Lucide's `text-wrap` (ISC; THIRD_PARTY_NOTICES.md): Lucide's `text-wrap`
  /// (`wrap-text` before Lucide renamed it) (ISC; THIRD_PARTY_NOTICES.md), for
  /// Reflow. Lucide writes the turn as `a1 1 0 0 1 0 7`, a radius the renderer
  /// grows to the half chord; here it is that radius, 3.5, outright. Lucide's
  /// own geometry (lucide-static 1.60.0), carried flat into the house box: the
  /// long edge 1024, the house stroke (`iconStrokeWidth`), round caps and
  /// joins, tight to the box (user, 2026-10-26).
  public struct TextWrapIconView: HTMLContent {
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
        path().d(M(705.79, 643.6), L(543.11, 806.28), L(705.79, 968.96))
        path().d(M(0.86, 426.7), L(787.12, 426.7), A(54.22, 54.22, 0, false, true, 787.12, 806.28), L(543.11, 806.28))
        path().d(M(0.86, 806.28), L(326.21, 806.28))
        path().d(M(0.86, 47.12), L(976.91, 47.12))
      }
      .class(stringIsEmpty(`class`) ? "text-wrap-icon-view" : "text-wrap-icon-view \(`class`)")
      .style { width(iconSize) }
      .viewBox(0, 0, 1024, 1002)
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
