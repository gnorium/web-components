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
        path().d(M(32.918, 982.523), L(522.11, 493.32))
        path().d(M(327.24, 688.2), L(436.56, 797.51), A(47.53, 47.53, 0, false, true, 436.56, 864.06), L(336.74, 963.86), A(47.53, 47.53, 0, false, true, 270.2, 963.86), L(160.88, 854.55))
        circle().cx(707.48).cy(307.96).r(261.41)
      }
      .class(stringIsEmpty(`class`) ? "key-icon-view" : "key-icon-view \(`class`)")
      .style { height(iconSize) }
      .viewBox(0, 0, 1015.44, 1024)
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
