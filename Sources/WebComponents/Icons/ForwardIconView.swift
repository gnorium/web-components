#if SERVER
  import CSSBuilder
  import CSSOMBuilder
  import DesignTokens
  import DOMBuilder
  import EmbeddedSwiftUtilities
  import HTMLBuilder
  import SVGBuilder
  import WebTypes

  /// Lucide's `forward` (ISC; THIRD_PARTY_NOTICES.md): Lucide's `forward` (ISC;
  /// THIRD_PARTY_NOTICES.md). Lucide's own geometry (lucide-static 1.60.0),
  /// carried flat into the house box: the long edge 1024, the house stroke
  /// (`iconStrokeWidth`), butt caps and miter joins, tight to the box (user,
  /// 2026-10-26).
  public struct ForwardIconView: HTMLContent {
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
        path().d(M(640.108, 668.072), L(957.68, 350.49), L(640.108, 32.917))
        path().d(M(46.75, 738.645), L(46.75, 578.23), A(227.74, 227.74, 0, false, true, 274.48, 350.49), L(957.68, 350.49))
      }
      .class(stringIsEmpty(`class`) ? "forward-icon-view" : "forward-icon-view \(`class`)")
      .style { width(iconSize) }
      .viewBox(0, 0, 1024, 738.65)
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
