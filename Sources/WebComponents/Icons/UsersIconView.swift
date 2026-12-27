#if SERVER
  import CSSBuilder
  import CSSOMBuilder
  import DOMBuilder
  import EmbeddedSwiftUtilities
  import HTMLBuilder
  import SVGBuilder
  import WebTypes

  /// Lucide's `users` (ISC; THIRD_PARTY_NOTICES.md): Users link mark.
  public struct UsersIconView: HTMLContent {
    let iconSize: CSS.Length
    let `class`: String

    public init(size: CSS.Length, class: String = "") {
      self.iconSize = size
      self.class = `class`
    }

    public func build() -> DOM.Node {
      svg {
        path().d(M(698.18, 931), L(698.18, 791.27), A(186.18, 186.18, 0, false, false, 512, 605.09), L(232.73, 605.09), A(186.18, 186.18, 0, false, false, 46.55, 791.27), L(46.55, 931))
        circle().cx(372.36).cy(232.73).r(186.18)
        path().d(M(977.45, 931), L(977.45, 791.27), A(186.18, 186.18, 0, false, false, 837.82, 611.14))
        path().d(M(698.18, 52.6), A(186.18, 186.18, 0, false, true, 698.18, 413.32))
      }
      .class(stringIsEmpty(`class`) ? "users-icon-view" : "users-icon-view \(`class`)")
      .style { width(iconSize) }
      .viewBox(0, 0, 1024, 931)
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
