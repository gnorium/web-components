#if SERVER
  import CSSBuilder
  import DOMBuilder
  import EmbeddedSwiftUtilities
  import HTMLBuilder
  import SVGBuilder
  import WebTypes

  /// Lucide's `refresh-cw-off` (ISC; THIRD_PARTY_NOTICES.md): Lucide's
  /// `refresh-cw-off` (ISC; THIRD_PARTY_NOTICES.md), for detaching. Lucide's
  /// own geometry (lucide-static 1.60.0), carried flat into the house box: the
  /// long edge 1024, the house stroke (`iconStrokeWidth`), round caps and
  /// joins, tight to the box (user, 2026-10-26).
  public struct RefreshClockwiseOffIconView: HTMLContent {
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
        path().d(M(942.7, 320.58), L(834.55, 212.43), A(466.59, 466.59, 0, false, false, 512, 81.3), C(464.14, 81.3, 417.73, 88.96, 374.65, 103.8), L(330.643, 118.959))
        path().d(M(367.125, 703.42), L(81.3, 703.42), L(81.3, 989.245))
        path().d(M(81.3, 558.545), L(81.3, 512), C(81.3, 392.84, 129.16, 285.16, 207.64, 207.64))
        path().d(M(81.3, 703.42), L(189.45, 811.57), A(466.59, 466.59, 0, false, false, 512, 942.7), C(631.16, 942.7, 738.84, 894.84, 816.36, 816.36))
        path().d(M(942.7, 465.455), L(942.7, 512), C(942.7, 559.86, 935.04, 606.27, 920.2, 649.35), L(905.041, 693.357))
        path().d(M(942.7, 34.755), L(942.7, 320.58), L(656.875, 320.58))
        path().d(M(991.087, 991.087), L(32.913, 32.913))
      }
      .class(stringIsEmpty(`class`) ? "refresh-clockwise-off-icon-view" : "refresh-clockwise-off-icon-view \(`class`)")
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
