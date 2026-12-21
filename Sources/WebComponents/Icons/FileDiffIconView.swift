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
  /// 1024, the house stroke (`iconStrokeWidth`), round caps and joins, tight to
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
        path().d(
          M(139.64, 977.45), A(93.09, 93.09, 0, 0, 1, 46.55, 884.36), V(139.64),
          A(93.09, 93.09, 0, 0, 1, 139.64, 46.55), H(512), A(111.71, 111.71, 0, 0, 1, 591.31, 79.41),
          L(758.32, 246.41), A(111.71, 111.71, 0, 0, 1, 791.27, 325.82), V(884.36),
          A(93.09, 93.09, 0, 0, 1, 698.18, 977.45), Z())
        path().d(M(279.27, 418.91), H(558.55))
        path().d(M(418.91, 558.55), V(279.27))
        path().d(M(279.27, 744.73), H(558.55))
      }
      .class(stringIsEmpty(`class`) ? "file-diff-icon-view" : "file-diff-icon-view \(`class`)")
      .style { height(iconSize) }
      .viewBox(0, 0, 837.82, 1024)
      .xmlns("http://www.w3.org/2000/svg")
      .fill(.none)
      .stroke(.currentColor)
      .strokeWidth(93.09)
      .strokeLinecap(.round)
      .strokeLinejoin(.round)
      .ariaHidden(true)
      .build()
    }
  }
#endif
