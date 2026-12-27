#if SERVER
  import CSSBuilder
  import CSSOMBuilder
  import DOMBuilder
  import EmbeddedSwiftUtilities
  import HTMLBuilder
  import SVGBuilder
  import WebTypes

  /// Lucide's `chart-no-axes-combined` (ISC; THIRD_PARTY_NOTICES.md): Baselines link mark.
  public struct ChartNoAxesCombinedIconView: HTMLContent {
    let iconSize: CSS.Length
    let `class`: String

    public init(size: CSS.Length, class: String = "") {
      self.iconSize = size
      self.class = `class`
    }

    public func build() -> DOM.Node {
      svg {
        path().d(M(512, 655.7), V(894.97))
        path().d(M(703.42, 590.57), V(894.97))
        path().d(M(894.84, 399.96), V(894.97))
        path().d(M(990.55, 33.59), L(576.79, 447.34), A(23.92, 23.92, 0, false, true, 542.92, 447.34), L(385.37, 289.8), A(23.92, 23.92, 0, false, false, 351.54, 289.8), L(33.45, 607.84))
        path().d(M(129.16, 773.57), V(894.97))
        path().d(M(320.58, 591.38), V(894.97))
      }
      .class(stringIsEmpty(`class`) ? "chart-no-axes-combined-icon-view" : "chart-no-axes-combined-icon-view \(`class`)")
      .style { width(iconSize) }
      .viewBox(0, 0, 1024, 895)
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
