#if SERVER
  import CSSBuilder
  import CSSOMBuilder
  import DesignTokens
  import DOMBuilder
  import EmbeddedSwiftUtilities
  import HTMLBuilder
  import SVGBuilder
  import WebTypes

  /// Lucide's `upload` (ISC; THIRD_PARTY_NOTICES.md): Lucide's `upload` (ISC;
  /// THIRD_PARTY_NOTICES.md). Lucide's own geometry (lucide-static 1.60.0),
  /// carried flat into the house box: the long edge 1024, the house stroke
  /// (`iconStrokeWidth`), butt caps and miter joins, tight to the box (user,
  /// 2026-10-26).
  public struct UploadIconView: HTMLContent {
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
        path().d(M(502.67, 66.35), L(502.67, 720.835))
        path().d(M(788.903, 352.572), L(502.67, 66.35), L(216.448, 352.572))
        path().d(M(958.63, 627.745), L(958.63, 876.94), L(958.63, 977.45), L(148.04, 977.45), L(46.72, 977.45), L(46.72, 627.745))
      }
      .class(stringIsEmpty(`class`) ? "upload-icon-view" : "upload-icon-view \(`class`)")
      .style { height(iconSize) }
      .viewBox(0, 0, 1006, 1024)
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
