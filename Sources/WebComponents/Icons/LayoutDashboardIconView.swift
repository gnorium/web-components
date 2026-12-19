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
        path().d("M98.26 46.55H356.85A51.72 51.72 0 0 1 408.57 98.26V460.28A51.72 51.72 0 0 1 356.85 512H98.26A51.72 51.72 0 0 1 46.55 460.28V98.26A51.72 51.72 0 0 1 98.26 46.55Z")
        path().d("M667.15 46.55H925.74A51.72 51.72 0 0 1 977.45 98.26V253.41A51.72 51.72 0 0 1 925.74 305.13H667.15A51.72 51.72 0 0 1 615.43 253.41V98.26A51.72 51.72 0 0 1 667.15 46.55Z")
        path().d("M667.15 512H925.74A51.72 51.72 0 0 1 977.45 563.72V925.74A51.72 51.72 0 0 1 925.74 977.45H667.15A51.72 51.72 0 0 1 615.43 925.74V563.72A51.72 51.72 0 0 1 667.15 512Z")
        path().d("M98.26 718.87H356.85A51.72 51.72 0 0 1 408.57 770.59V925.74A51.72 51.72 0 0 1 356.85 977.45H98.26A51.72 51.72 0 0 1 46.55 925.74V770.59A51.72 51.72 0 0 1 98.26 718.87Z")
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
