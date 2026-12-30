#if SERVER
  import CSSBuilder
  import CSSOMBuilder
  import DOMBuilder
  import EmbeddedSwiftUtilities
  import HTMLBuilder
  import SVGBuilder
  import WebTypes

  /// Lucide's `book-text` (ISC; THIRD_PARTY_NOTICES.md): Biblio-records mark.
  public struct BookTextIconView: HTMLContent {
    let iconSize: CSS.Length
    let `class`: String

    public init(size: CSS.Length, class: String = "") {
      self.iconSize = size
      self.class = `class`
    }

    public func build() -> DOM.Node {
      svg {
        path().d(M(46.55, 861.09), V(162.91), A(116.36, 116.36, 0, false, true, 162.91, 46.55), H(744.73), A(46.55, 46.55, 0, false, true, 791.27, 93.09), V(930.91), A(46.55, 46.55, 0, false, true, 744.73, 977.45), H(162.91), A(46.55, 46.55, 0, false, true, 162.91, 744.73), H(791.27))
        path().d(M(186.185, 465.45), H(651.635))
        path().d(M(186.185, 279.27), H(558.545))
      }
      .class(stringIsEmpty(`class`) ? "book-text-icon-view" : "book-text-icon-view \(`class`)")
      .style { height(iconSize) }
      .viewBox(0, 0, 838, 1024)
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
