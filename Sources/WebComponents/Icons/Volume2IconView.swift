#if SERVER
  import CSSBuilder
  import CSSOMBuilder
  import DesignTokens
  import DOMBuilder
  import EmbeddedSwiftUtilities
  import HTMLBuilder
  import SVGBuilder
  import WebTypes

  /// Lucide's `volume-2` (ISC; THIRD_PARTY_NOTICES.md): Lucide's `volume-2`
  /// (ISC; THIRD_PARTY_NOTICES.md). Lucide's own geometry (lucide-static
  /// 1.60.0), carried flat into the house box: the long edge 1024, the house
  /// stroke (`iconStrokeWidth`), butt caps and miter joins, tight to the box (user,
  /// 2026-10-26).
  public struct Volume2IconView: HTMLContent {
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
        path().d(M(465.45, 79.32), A(32.81, 32.81, 0, false, false, 409.46, 56.14), L(251.95, 213.6), A(65.16, 65.16, 0, false, true, 205.54, 232.82), L(93.09, 232.82), A(46.55, 46.55, 0, false, false, 46.55, 279.36), L(46.55, 558.64), A(46.55, 46.55, 0, false, false, 93.09, 605.18), L(205.54, 605.18), A(65.16, 65.16, 0, false, true, 251.95, 624.4), L(409.41, 781.91), A(32.81, 32.81, 0, false, false, 465.45, 758.69), Z())
        path().d(M(670.253, 242.124), L(698.18, 279.36), A(232.73, 232.73, 0, false, true, 698.18, 558.64), L(670.253, 595.876))
        path().d(M(821.848, 748.123), L(854.76, 715.21), A(418.91, 418.91, 0, false, false, 854.76, 122.79), L(821.848, 89.877))
      }
      .class(stringIsEmpty(`class`) ? "volume-2-icon-view" : "volume-2-icon-view \(`class`)")
      .style { width(iconSize) }
      .viewBox(0, 0, 1024, 839)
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
