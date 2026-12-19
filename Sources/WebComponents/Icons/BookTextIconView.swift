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
        path().d("M46.55 861.09V162.91A116.36 116.36 0 0 1 162.91 46.55H744.73A46.55 46.55 0 0 1 791.27 93.09V930.91A46.55 46.55 0 0 1 744.73 977.45H162.91A46.55 46.55 0 0 1 162.91 744.73H791.27")
        path().d("M232.73 465.45H605.09")
        path().d("M232.73 279.27H512")
      }
      .class(stringIsEmpty(`class`) ? "book-text-icon-view" : "book-text-icon-view \(`class`)")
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
