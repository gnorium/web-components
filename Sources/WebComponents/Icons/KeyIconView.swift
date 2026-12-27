#if SERVER
  import CSSBuilder
  import CSSOMBuilder
  import DesignTokens
  import DOMBuilder
  import EmbeddedSwiftUtilities
  import HTMLBuilder
  import SVGBuilder
  import WebTypes

  /// Lucide's `key` (ISC; THIRD_PARTY_NOTICES.md): Lucide's `key` (ISC;
  /// THIRD_PARTY_NOTICES.md). Lucide's own geometry (lucide-static 1.60.0),
  /// carried flat into the house box: the long edge 1024, the house stroke
  /// (`iconStrokeWidth`), butt caps and miter joins, tight to the box (user,
  /// 2026-10-26).
  public struct KeyIconView: HTMLContent {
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
        path().d(M(33.55, 949.61), L(489.83, 493.32))
        path().d(M(294.96, 688.2), L(404.28, 797.51), A(47.53, 47.53, 0, false, true, 404.28, 864.06), L(304.46, 963.87), A(47.53, 47.53, 0, false, true, 237.92, 963.87), L(128.6, 854.55))
        circle().cx(675.2).cy(307.96).r(261.41)
      }
      .class(stringIsEmpty(`class`) ? "key-icon-view" : "key-icon-view \(`class`)")
      .style { height(iconSize) }
      .viewBox(0, 0, 984, 1024)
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
