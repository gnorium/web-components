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
        path().d(M(362.57, 770.59), L(621.15, 512), L(362.57, 253.41))
        path().d(M(621.15, 512), L(0.55, 512))
        path().d(M(621.15, 46.55), L(828.02, 46.55), L(931.45, 46.55), L(931.45, 874.02), L(931.45, 977.45), L(621.15, 977.45))
      }
      .class(stringIsEmpty(`class`) ? "log-in-icon-view" : "log-in-icon-view \(`class`)")
      .style { height(iconSize) }
      .viewBox(0, 0, 978, 1024)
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
