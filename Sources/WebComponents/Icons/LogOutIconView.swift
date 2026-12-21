#if SERVER
  import CSSBuilder
  import DOMBuilder
  import EmbeddedSwiftUtilities
  import HTMLBuilder
  import SVGBuilder
  import WebTypes

  /// Lucide's `log-out` (ISC; THIRD_PARTY_NOTICES.md): Lucide's `log-out` (ISC;
  /// THIRD_PARTY_NOTICES.md), for signing out. Lucide's own geometry
  /// (lucide-static 1.60.0), carried flat into the house box: the long edge
  /// 1024, the house stroke (`iconStrokeWidth`), butt caps and miter joins, tight to
  /// the box (user, 2026-10-26).
  public struct LogOutIconView: HTMLContent {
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
        path().d(M(705.34, 755.99), L(958.65, 502.67), L(705.34, 249.36))
        path().d(M(958.65, 502.67), L(350.71, 502.67))
        path().d(M(350.71, 958.63), L(148.06, 958.63), L(46.74, 958.63), L(46.74, 148.04), L(46.74, 46.72), L(350.71, 46.72))
      }
      .class(stringIsEmpty(`class`) ? "log-out-icon-view" : "log-out-icon-view \(`class`)")
      .style { height(iconSize) }
      .viewBox(0, 0, 1024, 1006)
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
