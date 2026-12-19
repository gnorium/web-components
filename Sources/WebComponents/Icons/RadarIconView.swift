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
        path().d("M840.72 183A465.29 465.29 0 0 0 278.65 109.02")
        path().d("M139.53 232.79H139.99")
        path().d("M59.96 401.22A465.29 465.29 0 1 0 944.95 342.13")
        path().d("M709.05 314.68A279.18 279.18 0 1 0 336.35 729.26")
        path().d("M511.76 791.14H512.23")
        path().d("M790.47 496.14A279.18 279.18 0 0 1 687.18 729.26")
        path().d("M577.37 446.36L840.72 183")
        circle().cx(511.76).cy(511.96).r(93.06)
      }
      .class(stringIsEmpty(`class`) ? "radar-icon-view" : "radar-icon-view \(`class`)")
      .style { height(iconSize) }
      .viewBox(0, 0, 1023.67, 1024)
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
