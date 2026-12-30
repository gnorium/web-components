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
  /// box: the long edge 1024, the house stroke (`iconStrokeWidth`), butt caps
  /// and miter joins, tight to the box.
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
        path().d(M(512, 884.352), V(1023.99))
        path().d(M(512, 0.01), V(139.648))
        path().d(M(744.722, 884.352), V(1023.99))
        path().d(M(744.722, 0.01), V(139.648))
        path().d(M(0.01, 512), H(139.648))
        path().d(M(0.01, 744.722), H(139.648))
        path().d(M(0.01, 279.277), H(139.648))
        path().d(M(884.352, 512), H(1023.99))
        path().d(M(884.352, 744.722), H(1023.99))
        path().d(M(884.352, 279.277), H(1023.99))
        path().d(M(279.277, 884.352), V(1023.99))
        path().d(M(279.277, 0.01), V(139.648))
        rect().x(139.648).y(139.648).width(744.705).height(744.705)
        rect().x(325.824).y(325.824).width(372.352).height(372.352)
      }
      .class(stringIsEmpty(`class`) ? "cpu-icon-view" : "cpu-icon-view \(`class`)")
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
