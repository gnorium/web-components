#if SERVER
  import CSSBuilder
  import CSSOMBuilder
  import DOMBuilder
  import EmbeddedSwiftUtilities
  import HTMLBuilder
  import SVGBuilder
  import WebTypes

  /// Lucide's `link` (ISC; THIRD_PARTY_NOTICES.md): Lucide's `link` (ISC;
  /// THIRD_PARTY_NOTICES.md). Lucide's own geometry (lucide-static 1.60.0),
  /// carried flat into the house box: the long edge 1024, the house stroke
  /// (`iconStrokeWidth`), round caps and joins, tight to the box (user,
  /// 2026-10-26).
  public struct LinkIconView: HTMLContent {
    let iconSize: CSS.Length
    let `class`: String

    public init(size: CSS.Length, class: String = "") {
      self.iconSize = size
      self.class = `class`
    }

    public func build() -> DOM.Node {
      svg {
        path().d(
          M(418.38, 558.34), A(234.05, 234.05, 0, 0, 0, 771.33, 583.62), L(911.75, 443.19),
          A(234.05, 234.05, 0, 0, 0, 580.81, 112.25), L(500.3, 192.29))
        path().d(
          M(605.62, 464.72), A(234.05, 234.05, 0, 0, 0, 252.67, 439.45), L(112.25, 579.87),
          A(234.05, 234.05, 0, 0, 0, 443.19, 910.82), L(523.23, 830.77))
      }
      .class(stringIsEmpty(`class`) ? "link-icon-view" : "link-icon-view \(`class`)")
      .style { width(iconSize) }
      .viewBox(0, 0, 1024, 1023.06)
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
