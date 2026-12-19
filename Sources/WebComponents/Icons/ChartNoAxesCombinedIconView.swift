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
        path().d("M512 651.64V884.36")
        path().d("M698.18 588.29V884.36")
        path().d("M884.36 402.9V884.36")
        path().d("M977.45 46.55L575.02 448.98A23.27 23.27 0 0 1 542.07 448.98L388.84 295.75A23.27 23.27 0 0 0 355.93 295.75L46.55 605.09")
        path().d("M139.64 766.28V884.36")
        path().d("M325.82 589.08V884.36")
      }
      .class(stringIsEmpty(`class`) ? "chart-no-axes-combined-icon-view" : "chart-no-axes-combined-icon-view \(`class`)")
      .style { width(iconSize) }
      .viewBox(0, 0, 1024, 930.91)
      .xmlns("http://www.w3.org/2000/svg")
      .fill(.none)
      .stroke(.currentColor)
      .strokeWidth(93.09)
      .strokeLinecap(.round)
      .strokeLinejoin(.round)
      .ariaHidden(true)
      .build()
    }
  }
#endif
