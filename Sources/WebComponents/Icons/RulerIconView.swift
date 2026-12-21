#if SERVER
  import CSSBuilder
  import CSSOMBuilder
  import DOMBuilder
  import EmbeddedSwiftUtilities
  import HTMLBuilder
  import SVGBuilder
  import WebTypes

  /// Lucide's `ruler` (ISC; THIRD_PARTY_NOTICES.md): Quatrain (Calibration) mark.
  public struct RulerIconView: HTMLContent {
    let iconSize: CSS.Length
    let `class`: String

    public init(size: CSS.Length, class: String = "") {
      self.iconSize = size
      self.class = `class`
    }

    public func build() -> DOM.Node {
      svg {
        path().d(
          M(944.61, 665.45), A(111.67, 111.67, 0, 0, 1, 944.61, 823.64), L(823.64, 944.61),
          A(111.67, 111.67, 0, 0, 1, 665.45, 944.61), L(79.2, 358.36),
          A(112.13, 112.13, 0, 0, 1, 79.2, 200.17), L(200.17, 79.2),
          A(112.13, 112.13, 0, 0, 1, 358.36, 79.2), Z())
        path().d(M(628.22, 535.17), L(721.28, 442.11))
        path().d(M(488.64, 395.58), L(581.7, 302.53))
        path().d(M(349.06, 256), L(442.11, 162.95))
        path().d(M(767.81, 674.75), L(860.86, 581.7))
      }
      .class(stringIsEmpty(`class`) ? "ruler-icon-view" : "ruler-icon-view \(`class`)")
      .style { height(iconSize) }
      .viewBox(0, 0, 1024, 1024)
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
