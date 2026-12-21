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
        path().d(M(512, 921.34), V(1023.68))
        path().d(M(512, 0.32), V(102.66))
        path().d(M(767.84, 921.34), V(1023.68))
        path().d(M(767.84, 0.32), V(102.66))
        path().d(M(0.32, 512), H(102.66))
        path().d(M(0.32, 767.84), H(102.66))
        path().d(M(0.32, 256.16), H(102.66))
        path().d(M(921.34, 512), H(1023.68))
        path().d(M(921.34, 767.84), H(1023.68))
        path().d(M(921.34, 256.16), H(1023.68))
        path().d(M(256.16, 921.34), V(1023.68))
        path().d(M(256.16, 0.32), V(102.66))
        path().d(M(204.99, 102.66), H(819.01), A(102.34, 102.34, 0, 0, 1, 921.34, 204.99), V(819.01), A(102.34, 102.34, 0, 0, 1, 819.01, 921.34), H(204.99), A(102.34, 102.34, 0, 0, 1, 102.66, 819.01), V(204.99), A(102.34, 102.34, 0, 0, 1, 204.99, 102.66), Z())
        path().d(M(358.49, 307.33), H(665.51), A(51.17, 51.17, 0, 0, 1, 716.67, 358.49), V(665.51), A(51.17, 51.17, 0, 0, 1, 665.51, 716.67), H(358.49), A(51.17, 51.17, 0, 0, 1, 307.33, 665.51), V(358.49), A(51.17, 51.17, 0, 0, 1, 358.49, 307.33), Z())
      }
      .class(stringIsEmpty(`class`) ? "cpu-icon-view" : "cpu-icon-view \(`class`)")
      .style { width(iconSize) }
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
