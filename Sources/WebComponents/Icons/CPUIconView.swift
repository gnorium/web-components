#if SERVER
  import CSSBuilder
  import CSSOMBuilder
  import DOMBuilder
  import EmbeddedSwiftUtilities
  import HTMLBuilder
  import SVGBuilder
  import WebTypes

  /// Lucide's `cpu` (ISC; THIRD_PARTY_NOTICES.md): Computorium's room mark.
  /// Lucide's own geometry (lucide-static 1.60.0), carried flat into the house
  /// box: the long edge 1024, the house stroke (`iconStrokeWidth`), round caps
  /// and joins, tight to the box.
  public struct CPUIconView: HTMLContent {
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
        path().d("M512 884.36V977.45")
        path().d("M512 46.55V139.64")
        path().d("M744.73 884.36V977.45")
        path().d("M744.73 46.55V139.64")
        path().d("M46.55 512H139.64")
        path().d("M46.55 744.73H139.64")
        path().d("M46.55 279.27H139.64")
        path().d("M884.36 512H977.45")
        path().d("M884.36 744.73H977.45")
        path().d("M884.36 279.27H977.45")
        path().d("M279.27 884.36V977.45")
        path().d("M279.27 46.55V139.64")
        path().d("M232.73 139.64H791.27A93.09 93.09 0 0 1 884.36 232.73V791.27A93.09 93.09 0 0 1 791.27 884.36H232.73A93.09 93.09 0 0 1 139.64 791.27V232.73A93.09 93.09 0 0 1 232.73 139.64Z")
        path().d("M372.36 325.82H651.64A46.55 46.55 0 0 1 698.18 372.36V651.64A46.55 46.55 0 0 1 651.64 698.18H372.36A46.55 46.55 0 0 1 325.82 651.64V372.36A46.55 46.55 0 0 1 372.36 325.82Z")
      }
      .class(stringIsEmpty(`class`) ? "cpu-icon-view" : "cpu-icon-view \(`class`)")
      .style { width(iconSize) }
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
