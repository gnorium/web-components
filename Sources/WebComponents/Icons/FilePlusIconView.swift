#if SERVER
  import CSSBuilder
  import CSSOMBuilder
  import DesignTokens
  import DOMBuilder
  import EmbeddedSwiftUtilities
  import HTMLBuilder
  import SVGBuilder
  import WebTypes

  /// Lucide's `file-plus` (ISC; THIRD_PARTY_NOTICES.md): Lucide's `file-plus`
  /// (ISC; THIRD_PARTY_NOTICES.md). Lucide's own geometry (lucide-static
  /// 1.60.0), carried flat into the house box: the long edge 1024, the house
  /// stroke (`iconStrokeWidth`), butt caps and miter joins, tight to the box (user,
  /// 2026-10-26).
  public struct FilePlusIconView: HTMLContent {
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
        path().d(M(139.64, 978.45), L(46.55, 978.45), L(46.55, 140.64), L(46.55, 47.55), L(512, 47.55), L(558.49, 47.48), L(758.32, 247.41), L(791.35, 280.25), L(791.27, 885.36), L(791.27, 978.45), Z())
        path().d(M(512, 47.55), L(512, 280.27), L(512, 326.82), L(791.27, 326.82))
        path().d(M(279.27, 652.64), L(558.55, 652.64))
        path().d(M(418.91, 792.27), L(418.91, 513))
      }
      .class(stringIsEmpty(`class`) ? "file-plus-icon-view" : "file-plus-icon-view \(`class`)")
      .style { height(iconSize) }
      .viewBox(0, 0, 838, 1024)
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
