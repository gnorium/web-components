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
        path().d(M(751.781, 582.525), L(563.716, 770.59), L(751.781, 958.655))
        path().d(M(0.01, 408.573), L(796.436, 408.573), A(51.711, 51.711, 0, false, true, 796.436, 770.59), L(563.716, 770.59))
        path().d(M(0.01, 770.59), L(403.397, 770.59))
        path().d(M(0.01, 46.555), L(1023.99, 46.555))
      }
      .class(stringIsEmpty(`class`) ? "text-wrap-icon-view" : "text-wrap-icon-view \(`class`)")
      .style { width(iconSize) }
      .viewBox(0, 0, 1024, 991.59)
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
