#if SERVER
  import CSSBuilder
  import CSSOMBuilder
  import DesignTokens
  import DOMBuilder
  import EmbeddedSwiftUtilities
  import HTMLBuilder
  import SVGBuilder
  import WebTypes

  /// Lucide's `reply` (ISC; THIRD_PARTY_NOTICES.md): horizontal mirror of
  /// `ForwardIconView` carried flat into the house 1024-wide tight box with
  /// the house stroke (`93.09`), butt caps, and miter joins.
  public struct ReplyIconView: HTMLContent {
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
        path().d(M(383.892, 668.072), L(66.32, 350.49), L(383.892, 32.917))
        path().d(M(977.25, 738.645), L(977.25, 578.23), A(227.74, 227.74, 0, false, false, 749.52, 350.49), L(66.32, 350.49))
      }
      .class(stringIsEmpty(`class`) ? "reply-icon-view" : "reply-icon-view \(`class`)")
      .style { width(iconSize) }
      .viewBox(0, 0, 1024, 738.65)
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
