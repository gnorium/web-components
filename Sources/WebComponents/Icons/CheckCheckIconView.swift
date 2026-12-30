#if SERVER
  import CSSBuilder
  import CSSOMBuilder
  import DesignTokens
  import DOMBuilder
  import EmbeddedSwiftUtilities
  import HTMLBuilder
  import SVGBuilder
  import WebTypes

  /// Lucide's `check-check` (ISC; THIRD_PARTY_NOTICES.md): Lucide's
  /// `check-check` (ISC; THIRD_PARTY_NOTICES.md). Lucide's own geometry
  /// (lucide-static 1.60.0), carried flat into the house box: the long edge
  /// 1024, the house stroke (`iconStrokeWidth`), butt caps and miter joins, tight to
  /// the box (user, 2026-10-26).
  public struct CheckCheckIconView: HTMLContent {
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
        path().d(M(799.747, 32.913), L(272.72, 559.94), L(32.914, 320.124))
        path().d(M(991.087, 224.413), L(631.63, 583.86), L(526.95, 479.165))
      }
      .class(stringIsEmpty(`class`) ? "check-check-icon-view" : "check-check-icon-view \(`class`)")
      .style { width(iconSize) }
      .viewBox(0, 0, 1024, 649.7)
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
