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
        path().d(M(512, 599.3), V(915.468))
        path().d(M(690.466, 538.577), V(915.468))
        path().d(M(868.932, 360.866), V(915.468))
        path().d(M(991.078, 32.923), L(572.406, 451.585), A(22.301, 22.301, 0, false, true, 540.828, 451.585), L(393.939, 304.706), A(22.301, 22.301, 0, false, false, 362.399, 304.706), L(32.92, 634.133))
        path().d(M(155.068, 709.193), V(915.468))
        path().d(M(333.534, 539.333), V(915.468))
      }
      .class(stringIsEmpty(`class`) ? "chart-no-axes-combined-icon-view" : "chart-no-axes-combined-icon-view \(`class`)")
      .style { width(iconSize) }
      .viewBox(0, 0, 1024, 915.49)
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
