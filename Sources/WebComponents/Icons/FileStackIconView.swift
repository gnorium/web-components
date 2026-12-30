#if SERVER
  import CSSBuilder
  import CSSOMBuilder
  import DesignTokens
  import DOMBuilder
  import EmbeddedSwiftUtilities
  import HTMLBuilder
  import SVGBuilder
  import WebTypes

  /// Lucide's `file-stack` (ISC; THIRD_PARTY_NOTICES.md): Lucide's `file-stack`
  /// (ISC; THIRD_PARTY_NOTICES.md). Lucide's own geometry (lucide-static
  /// 1.60.0), carried flat into the house box: the long edge 1024, the house
  /// stroke (`iconStrokeWidth`), butt caps and miter joins, tight to the box (user,
  /// 2026-10-26).
  public struct FileStackIconView: HTMLContent {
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
        path().d(M(418.92, 884.365), L(418.9, 977.45), L(93.09, 977.45), L(46.56, 977.44), L(46.55, 558.55), L(46.55, 465.465))
        path().d(M(651.64, 651.635), L(651.64, 744.73), L(325.82, 744.73), L(279.27, 744.73), L(279.27, 325.82), L(279.27, 232.725))
        path().d(M(884.36, 232.73), L(884.36, 194.17), L(764, 73.82), L(736.74, 46.55), L(558.55, 46.55), L(512.01, 46.55), L(512, 465.45), L(512, 512), L(837.82, 512), L(884.36, 511.99), Z())
      }
      .class(stringIsEmpty(`class`) ? "file-stack-icon-view" : "file-stack-icon-view \(`class`)")
      .style { height(iconSize) }
      .viewBox(0, 0, 931, 1024)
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
