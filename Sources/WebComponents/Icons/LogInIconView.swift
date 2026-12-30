#if SERVER
  import CSSBuilder
  import DOMBuilder
  import EmbeddedSwiftUtilities
  import HTMLBuilder
  import SVGBuilder
  import WebTypes

  /// Lucide's `log-in` (ISC; THIRD_PARTY_NOTICES.md): Lucide's `log-in` (ISC;
  /// THIRD_PARTY_NOTICES.md), for signing in. Lucide's own geometry
  /// (lucide-static 1.60.0), carried flat into the house box: the long edge
  /// 1024, the house stroke (`iconStrokeWidth`), butt caps and miter joins, tight to
  /// the box (user, 2026-10-26).
  public struct LogInIconView: HTMLContent {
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
        path().d(M(375.658, 803.503), L(667.15, 512), L(375.658, 220.497))
        path().d(M(667.15, 512), L(0.005, 512))
        path().d(M(620.605, 46.55), L(874.02, 46.55), L(977.45, 46.55), L(977.45, 874.02), L(977.45, 977.45), L(620.605, 977.45))
      }
      .class(stringIsEmpty(`class`) ? "log-in-icon-view" : "log-in-icon-view \(`class`)")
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
