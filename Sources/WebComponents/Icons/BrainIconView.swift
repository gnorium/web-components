#if SERVER
  import CSSBuilder
  import CSSOMBuilder
  import DOMBuilder
  import EmbeddedSwiftUtilities
  import HTMLBuilder
  import SVGBuilder
  import WebTypes

  /// Lucide's `brain` (ISC; THIRD_PARTY_NOTICES.md): Disputorium's room mark.
  /// Lucide's own geometry (lucide-static 1.60.0), carried flat into the house
  /// box: the long edge 1024, the house stroke (`iconStrokeWidth`), butt caps
  /// and miter joins, tight to the box.
  public struct BrainIconView: HTMLContent {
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
        path().d(M(512, 791.12), V(186.11))
        path().d(M(696.295, 571.489), L(651.62, 558.43), A(194.07, 194.07, 0, false, true, 512, 372.27), A(194.07, 194.07, 0, false, true, 372.38, 558.43), L(327.705, 571.489))
        path().d(M(757.548, 288.344), L(777.6, 246.34), A(139.61, 139.61, 0, true, false, 512, 186.11), A(139.61, 139.61, 0, true, false, 246.4, 246.34), L(266.452, 288.344))
        path().d(M(791.05, 191.93), A(186.16, 186.16, 0, false, true, 908.6, 460.46))
        path().d(M(744.685, 791.107), L(791.23, 791.12), A(186.16, 186.16, 0, false, false, 884.31, 443.71))
        path().d(M(882.78, 767.01), A(186.16, 186.16, 0, true, true, 512, 791.07), A(186.16, 186.16, 0, true, true, 141.22, 767.01))
        path().d(M(279.315, 791.107), L(232.77, 791.12), A(186.16, 186.16, 0, false, true, 139.69, 443.71))
        path().d(M(232.95, 191.93), A(186.16, 186.16, 0, false, false, 115.4, 460.46))
      }
      .class(stringIsEmpty(`class`) ? "brain-icon-view" : "brain-icon-view \(`class`)")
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
