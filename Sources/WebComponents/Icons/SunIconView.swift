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
        circle().cx(512).cy(512).r(204.67)
        path().d(M(512, 0.32), L(512, 102.66))
        path().d(M(512, 921.34), L(512, 1023.68))
        path().d(M(150.24, 150.24), L(222.38, 222.38))
        path().d(M(801.62, 801.62), L(873.76, 873.76))
        path().d(M(0.32, 512), L(102.66, 512))
        path().d(M(921.34, 512), L(1023.68, 512))
        path().d(M(222.38, 801.62), L(150.24, 873.76))
        path().d(M(873.76, 150.24), L(801.62, 222.38))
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
