#if SERVER
  import CSSBuilder
  import CSSOMBuilder
  import DesignTokens
  import DOMBuilder
  import EmbeddedSwiftUtilities
  import HTMLBuilder
  import SVGBuilder
  import WebTypes

  /// Lucide's `sliders-vertical` (ISC; THIRD_PARTY_NOTICES.md): Lucide's
  /// `sliders-vertical` (ISC; THIRD_PARTY_NOTICES.md). Lucide's own geometry
  /// (lucide-static 1.60.0), carried flat into the house box: the long edge
  /// 1024, the house stroke (`iconStrokeWidth`), butt caps and miter joins, tight to
  /// the box (user, 2026-10-26).
  public struct SlidersVerticalIconView: HTMLContent {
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
        path().d(M(372, 284.58), L(652, 284.58))
        path().d(M(512, 1024), L(512, 465.455))
        path().d(M(512, 284.58), L(512, 0))
        path().d(M(744, 739.42), L(1024, 739.42))
        path().d(M(884, 558.545), L(884, 0))
        path().d(M(884, 1024), L(884, 739.42))
        path().d(M(0, 625.7), L(280, 625.7))
        path().d(M(140, 444.845), L(140, 0))
        path().d(M(140, 1024), L(140, 625.7))
      }
      .class(stringIsEmpty(`class`) ? "sliders-vertical-icon-view" : "sliders-vertical-icon-view \(`class`)")
      .style { height(iconSize) }
      .viewBox(0, 0, 1024, 1024)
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
