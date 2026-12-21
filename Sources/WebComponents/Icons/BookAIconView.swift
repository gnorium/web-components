#if SERVER
  import CSSBuilder
  import CSSOMBuilder
  import DOMBuilder
  import EmbeddedSwiftUtilities
  import HTMLBuilder
  import SVGBuilder
  import WebTypes

  /// Lucide's `book-a` (ISC; THIRD_PARTY_NOTICES.md): Lexico-records mark.
  public struct BookAIconView: HTMLContent {
    let iconSize: CSS.Length
    let `class`: String

    public init(size: CSS.Length, class: String = "") {
      self.iconSize = size
      self.class = `class`
    }

    public func build() -> DOM.Node {
      svg {
        path().d(
          M(46.55, 861.09), V(162.91), A(116.36, 116.36, 0, 0, 1, 162.91, 46.55), H(744.73),
          A(46.55, 46.55, 0, 0, 1, 791.27, 93.09), V(930.91), A(46.55, 46.55, 0, 0, 1, 744.73, 977.45),
          H(162.91), A(46.55, 46.55, 0, 0, 1, 162.91, 744.73), H(791.27))
        path().d(M(232.73, 558.55), L(418.91, 232.73), L(605.09, 558.55))
        path().d(M(283.93, 465.45), H(549.24))
      }
      .class(stringIsEmpty(`class`) ? "book-a-icon-view" : "book-a-icon-view \(`class`)")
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
