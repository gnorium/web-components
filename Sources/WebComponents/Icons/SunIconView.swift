#if SERVER
  import CSSBuilder
  import DOMBuilder
  import EmbeddedSwiftUtilities
  import HTMLBuilder
  import SVGBuilder
  import WebTypes

  /// Lucide's `sun` (ISC; THIRD_PARTY_NOTICES.md): Lucide's `sun` (ISC;
  /// THIRD_PARTY_NOTICES.md), for the light color scheme. Lucide's own geometry
  /// (lucide-static 1.60.0), carried flat into the house box: the long edge
  /// 1024, the house stroke (`iconStrokeWidth`), butt caps and miter joins, tight to
  /// the box (user, 2026-10-26).
  public struct SunIconView: HTMLContent {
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
        circle().cx(512).cy(512).r(186.176)
        path().d(M(512, 0.01), L(512, 186.193))
        path().d(M(512, 837.807), L(512, 1023.99))
        path().d(M(150.016, 150.016), L(281.462, 281.462))
        path().d(M(742.538, 742.538), L(873.984, 873.984))
        path().d(M(0.01, 512), L(186.193, 512))
        path().d(M(837.807, 512), L(1023.99, 512))
        path().d(M(281.462, 742.538), L(150.016, 873.984))
        path().d(M(873.984, 150.016), L(742.538, 281.462))
      }
      .class(stringIsEmpty(`class`) ? "sun-icon-view" : "sun-icon-view \(`class`)")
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
