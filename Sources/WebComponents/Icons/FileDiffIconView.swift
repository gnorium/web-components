#if SERVER
  import CSSBuilder
  import CSSOMBuilder
  import DOMBuilder
  import EmbeddedSwiftUtilities
  import HTMLBuilder
  import SVGBuilder
  import WebTypes

  /// Lucide's `file-diff` (ISC; THIRD_PARTY_NOTICES.md): a palinode's mark (an
  /// amendment to an existing record or prompt). Lucide's own geometry
  /// (lucide-static 1.60.0), carried flat into the house box: the long edge
  /// 1024, the house stroke (`iconStrokeWidth`), butt caps and miter joins, tight to
  /// the box.
  public struct FileDiffIconView: HTMLContent {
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
        path().d(M(46.55, 977.45), V(46.55), H(558.2), L(791.35, 279.7), V(977.45), Z())
        path().d(M(232.725, 418.91), H(605.095))
        path().d(M(418.91, 605.095), V(232.725))
        path().d(M(232.725, 744.73), H(605.095))
      }
      .class(stringIsEmpty(`class`) ? "file-diff-icon-view" : "file-diff-icon-view \(`class`)")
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
