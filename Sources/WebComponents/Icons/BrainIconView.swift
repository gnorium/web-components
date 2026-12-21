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
  /// box: the long edge 1024, the house stroke (`iconStrokeWidth`), round caps
  /// and joins, tight to the box.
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
        path().d(
          M(651.62, 558.43), A(194.07, 194.07, 0, 0, 1, 512, 372.27),
          A(194.07, 194.07, 0, 0, 1, 372.38, 558.43))
        path().d(
          M(777.6, 246.34), A(139.62, 139.62, 0, 1, 0, 512, 186.11),
          A(139.62, 139.62, 0, 1, 0, 246.4, 246.34))
        path().d(M(791.05, 191.93), A(186.16, 186.16, 0, 0, 1, 908.6, 460.46))
        path().d(M(791.23, 791.12), A(186.16, 186.16, 0, 0, 0, 884.31, 443.71))
        path().d(
          M(882.78, 767.01), A(186.16, 186.16, 0, 1, 1, 512, 791.07),
          A(186.16, 186.16, 0, 1, 1, 141.22, 767.01))
        path().d(M(232.77, 791.12), A(186.16, 186.16, 0, 0, 1, 139.69, 443.71))
        path().d(M(232.95, 191.93), A(186.16, 186.16, 0, 0, 0, 115.4, 460.46))
      }
      .class(stringIsEmpty(`class`) ? "brain-icon-view" : "brain-icon-view \(`class`)")
      .style { width(iconSize) }
      .viewBox(0, 0, 1024, 1024)
      .xmlns("http://www.w3.org/2000/svg")
      .fill(.none)
      .stroke(.currentColor)
      .strokeWidth(93.08)
      .strokeLinecap(.round)
      .strokeLinejoin(.round)
      .ariaHidden(true)
      .build()
    }
  }
#endif
