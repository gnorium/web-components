#if SERVER
  import CSSBuilder
  import CSSOMBuilder
  import DOMBuilder
  import EmbeddedSwiftUtilities
  import HTMLBuilder
  import SVGBuilder
  import WebTypes

  /// Lucide's `layout-dashboard` (ISC; THIRD_PARTY_NOTICES.md): Dashboard link mark.
  public struct LayoutDashboardIconView: HTMLContent {
    let iconSize: CSS.Length
    let `class`: String

    public init(size: CSS.Length, class: String = "") {
      self.iconSize = size
      self.class = `class`
    }

    public func build() -> DOM.Node {
      svg {
        path().d(
          M(98.26, 46.55), H(356.85), A(51.72, 51.72, 0, 0, 1, 408.57, 98.26), V(460.28),
          A(51.72, 51.72, 0, 0, 1, 356.85, 512), H(98.26), A(51.72, 51.72, 0, 0, 1, 46.55, 460.28),
          V(98.26), A(51.72, 51.72, 0, 0, 1, 98.26, 46.55), Z())
        path().d(
          M(667.15, 46.55), H(925.74), A(51.72, 51.72, 0, 0, 1, 977.45, 98.26), V(253.41),
          A(51.72, 51.72, 0, 0, 1, 925.74, 305.13), H(667.15), A(51.72, 51.72, 0, 0, 1, 615.43, 253.41),
          V(98.26), A(51.72, 51.72, 0, 0, 1, 667.15, 46.55), Z())
        path().d(
          M(667.15, 512), H(925.74), A(51.72, 51.72, 0, 0, 1, 977.45, 563.72), V(925.74),
          A(51.72, 51.72, 0, 0, 1, 925.74, 977.45), H(667.15), A(51.72, 51.72, 0, 0, 1, 615.43, 925.74),
          V(563.72), A(51.72, 51.72, 0, 0, 1, 667.15, 512), Z())
        path().d(
          M(98.26, 718.87), H(356.85), A(51.72, 51.72, 0, 0, 1, 408.57, 770.59), V(925.74),
          A(51.72, 51.72, 0, 0, 1, 356.85, 977.45), H(98.26), A(51.72, 51.72, 0, 0, 1, 46.55, 925.74),
          V(770.59), A(51.72, 51.72, 0, 0, 1, 98.26, 718.87), Z())
      }
      .class(stringIsEmpty(`class`) ? "layout-dashboard-icon-view" : "layout-dashboard-icon-view \(`class`)")
      .style { height(iconSize) }
      .viewBox(0, 0, 1024, 1024)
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
