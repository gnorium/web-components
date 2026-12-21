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
        path().d(M(512, 884.36), V(977.45))
        path().d(M(512, 46.55), V(139.64))
        path().d(M(744.73, 884.36), V(977.45))
        path().d(M(744.73, 46.55), V(139.64))
        path().d(M(46.55, 512), H(139.64))
        path().d(M(46.55, 744.73), H(139.64))
        path().d(M(46.55, 279.27), H(139.64))
        path().d(M(884.36, 512), H(977.45))
        path().d(M(884.36, 744.73), H(977.45))
        path().d(M(884.36, 279.27), H(977.45))
        path().d(M(279.27, 884.36), V(977.45))
        path().d(M(279.27, 46.55), V(139.64))
        path().d(
          M(232.73, 139.64), H(791.27), A(93.09, 93.09, 0, 0, 1, 884.36, 232.73), V(791.27),
          A(93.09, 93.09, 0, 0, 1, 791.27, 884.36), H(232.73), A(93.09, 93.09, 0, 0, 1, 139.64, 791.27),
          V(232.73), A(93.09, 93.09, 0, 0, 1, 232.73, 139.64), Z())
        path().d(
          M(372.36, 325.82), H(651.64), A(46.55, 46.55, 0, 0, 1, 698.18, 372.36), V(651.64),
          A(46.55, 46.55, 0, 0, 1, 651.64, 698.18), H(372.36), A(46.55, 46.55, 0, 0, 1, 325.82, 651.64),
          V(372.36), A(46.55, 46.55, 0, 0, 1, 372.36, 325.82), Z())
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
