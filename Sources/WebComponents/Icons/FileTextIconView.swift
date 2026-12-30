  import CSSBuilder
  import CSSOMBuilder
  import DesignTokens
  import DOMBuilder
  import HTMLBuilder
  import EmbeddedSwiftUtilities
  import SVGBuilder
  import WebTypes

  /// Lucide's `file-text` (ISC; THIRD_PARTY_NOTICES.md): Lucide's `file-text`
  /// (ISC; THIRD_PARTY_NOTICES.md). Lucide's own geometry (lucide-static
  /// 1.60.0), carried flat into the house box: the long edge 1024, the house
  /// stroke (`iconStrokeWidth`), butt caps and miter joins, tight to the box (user,
  /// 2026-10-26).
  public struct FileTextIconView: HTMLContent {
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
        path().d(M(139.64, 977.45), L(46.55, 977.45), L(46.55, 139.64), L(46.55, 46.55), L(512, 46.55), L(558.49, 46.55), L(758.32, 246.41), L(791.35, 279.25), L(791.27, 884.36), L(791.27, 977.45), Z())
        path().d(M(512, 46.55), L(512, 279.27), L(512, 325.82), L(791.27, 325.82))
        path().d(M(372.36, 372.36), L(186.185, 372.36))
        path().d(M(651.635, 558.55), L(186.185, 558.55))
        path().d(M(651.635, 744.73), L(186.185, 744.73))
      }
      .class(stringIsEmpty(`class`) ? "file-text-icon-view" : "file-text-icon-view \(`class`)")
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
