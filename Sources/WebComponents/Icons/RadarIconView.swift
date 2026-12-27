#if SERVER
  import CSSBuilder
  import CSSOMBuilder
  import DOMBuilder
  import EmbeddedSwiftUtilities
  import HTMLBuilder
  import SVGBuilder
  import WebTypes

  /// Lucide's `radar` (ISC; THIRD_PARTY_NOTICES.md): Mission Control's room mark.
  public struct RadarIconView: HTMLContent {
    let iconSize: CSS.Length
    let `class`: String

    public init(size: CSS.Length, class: String = "") {
      self.iconSize = size
      self.class = `class`
    }

    public func build() -> DOM.Node {
      svg {
        path().d(M(840.72, 183), A(465.29, 465.29, 0, false, false, 278.65, 109.02))
        path().d(M(93.21, 232.79), H(186.31))
        path().d(M(59.96, 401.22), A(465.29, 465.29, 0, true, false, 944.95, 342.13))
        path().d(M(709.05, 314.68), A(279.18, 279.18, 0, true, false, 336.35, 729.26))
        path().d(M(465.45, 791.14), H(558.54))
        path().d(M(790.47, 496.14), A(279.18, 279.18, 0, false, true, 687.18, 729.26))
        path().d(M(577.37, 446.36), L(840.72, 183))
        circle().cx(511.76).cy(511.96).r(93.06)
      }
      .class(stringIsEmpty(`class`) ? "radar-icon-view" : "radar-icon-view \(`class`)")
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
