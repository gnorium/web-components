#if SERVER
  import CSSBuilder
  import DOMBuilder
  import EmbeddedSwiftUtilities
  import HTMLBuilder
  import SVGBuilder
  import WebTypes

  /// Lucide's `minimize` (ISC; THIRD_PARTY_NOTICES.md): Lucide's `minimize`
  /// (ISC; THIRD_PARTY_NOTICES.md), to leave full screen. Lucide's own geometry
  /// (lucide-static 1.60.0), carried flat into the house box: the long edge
  /// 1024, the house stroke (`iconStrokeWidth`), butt caps and miter joins, tight to
  /// the box (user, 2026-10-26).
  public struct MinimizeIconView: HTMLContent {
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
        path().d(M(305.129, 0.01), L(305.129, 201.703), L(305.129, 305.129), L(0.01, 305.129))
        path().d(M(1023.99, 305.129), L(822.297, 305.129), L(718.871, 305.129), L(718.871, 0.01))
        path().d(M(0.01, 718.871), L(201.703, 718.871), L(305.129, 718.871), L(305.129, 1023.99))
        path().d(M(718.871, 1023.99), L(718.871, 822.297), L(718.871, 718.871), L(1023.99, 718.871))
      }
      .class(stringIsEmpty(`class`) ? "minimize-icon-view" : "minimize-icon-view \(`class`)")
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
