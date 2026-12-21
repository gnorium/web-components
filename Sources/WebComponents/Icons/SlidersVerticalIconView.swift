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
        path().d(M(398.3, 284.58), L(625.7, 284.58))
        path().d(M(512, 1023.68), L(512, 512))
        path().d(M(512, 284.58), L(512, 0.32))
        path().d(M(796.27, 739.42), L(1023.68, 739.42))
        path().d(M(909.98, 512), L(909.98, 0.32))
        path().d(M(909.98, 1023.68), L(909.98, 739.42))
        path().d(M(0.32, 625.7), L(227.73, 625.7))
        path().d(M(114.02, 398.3), L(114.02, 0.32))
        path().d(M(114.02, 1023.68), L(114.02, 625.7))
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
