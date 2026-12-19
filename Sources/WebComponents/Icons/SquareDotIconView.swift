#if SERVER
  import CSSBuilder
  import CSSOMBuilder
  import DOMBuilder
  import EmbeddedSwiftUtilities
  import HTMLBuilder
  import SVGBuilder
  import WebTypes

  /// Lucide's `square-dot` (ISC; THIRD_PARTY_NOTICES.md): Sentiment mark
  /// (abstract core dot distilled from a range of views/artifacts).
  public struct SquareDotIconView: HTMLContent {
    let iconSize: CSS.Length
    let `class`: String

    public init(size: CSS.Length, class: String = "") {
      self.iconSize = size
      self.class = `class`
    }

    public func build() -> DOM.Node {
      svg {
        path().d("M149.98 46.55H874.02A103.43 103.43 0 0 1 977.45 149.98V874.02A103.43 103.43 0 0 1 874.02 977.45H149.98A103.43 103.43 0 0 1 46.55 874.02V149.98A103.43 103.43 0 0 1 149.98 46.55Z")
        circle().cx(512).cy(512).r(51.72)
      }
      .class(stringIsEmpty(`class`) ? "square-dot-icon-view" : "square-dot-icon-view \(`class`)")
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
