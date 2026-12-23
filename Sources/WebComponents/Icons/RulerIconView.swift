#if SERVER
  import CSSBuilder
  import CSSOMBuilder
  import DOMBuilder
  import EmbeddedSwiftUtilities
  import HTMLBuilder
  import SVGBuilder
  import WebTypes

  /// Lucide's `ruler` (ISC; THIRD_PARTY_NOTICES.md): Quatrain (Calibration) mark.
  public struct RulerIconView: HTMLContent {
    let iconSize: CSS.Length
    let `class`: String

    public init(size: CSS.Length, class: String = "") {
      self.iconSize = size
      self.class = `class`
    }

    public func build() -> DOM.Node {
      svg {
        path().d(M(889.28, 645.83), L(958.49, 714.8), L(783.78, 889.28), L(714.8, 958.49), L(134.55, 378.01), L(65.91, 309.02), L(240.05, 134.55), L(309.02, 65.91), Z())
        path().d(M(580.36, 565.21), L(694.52, 451.05))
        path().d(M(458.63, 443.47), L(572.79, 329.32))
        path().d(M(336.9, 321.74), L(451.05, 207.59))
        path().d(M(702.09, 686.94), L(816.24, 572.79))
      }
      .class(stringIsEmpty(`class`) ? "ruler-icon-view" : "ruler-icon-view \(`class`)")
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
