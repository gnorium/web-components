#if SERVER
  import CSSBuilder
  import DOMBuilder
  import EmbeddedSwiftUtilities
  import HTMLBuilder
  import SVGBuilder
  import WebTypes

  /// Lucide's `minimize` (ISC; THIRD_PARTY_NOTICES.md): Lucide's `minimize`
  /// (ISC; THIRD_PARTY_NOTICES.md), to leave full screen. Lucide's own geometry
  /// (lucide-static 1.60.0), carried flat into the house box: the long edge
  /// 1024, the house stroke (`iconStrokeWidth`), butt caps and miter joins, tight to
  /// the box (user, 2026-10-26).
  public struct MinimizeIconView: HTMLContent {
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
        path().d(M(284.58, 0.32), L(284.58, 170.88), L(284.58, 284.58), L(0.32, 284.58))
        path().d(M(1023.68, 284.58), L(853.12, 284.58), L(739.42, 284.58), L(739.42, 0.32))
        path().d(M(0.32, 739.42), L(170.88, 739.42), L(284.58, 739.42), L(284.58, 1023.68))
        path().d(M(739.42, 1023.68), L(739.42, 853.12), L(739.42, 739.42), L(1023.68, 739.42))
      }
      .class(stringIsEmpty(`class`) ? "minimize-icon-view" : "minimize-icon-view \(`class`)")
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
