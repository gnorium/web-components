#if SERVER
  import CSSBuilder
  import DOMBuilder
  import EmbeddedSwiftUtilities
  import HTMLBuilder
  import SVGBuilder
  import WebTypes

  /// Lucide's `code-xml` (ISC; THIRD_PARTY_NOTICES.md): Lucide's `code-xml`
  /// (`</>`) (ISC; THIRD_PARTY_NOTICES.md), the Raw switch of a TEI/XML source.
  /// Lucide's own geometry (lucide-static 1.60.0), carried flat into the house
  /// box: the long edge 1024, the house stroke (`iconStrokeWidth`), round caps
  /// and joins, tight to the box (user, 2026-10-26).
  public struct CodeXMLIconView: HTMLContent {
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
        path().d(M(746.598, 626.247), L(957.85, 414.994), L(746.598, 203.742))
        path().d(M(277.402, 203.742), L(66.15, 414.994), L(277.402, 626.247))
        path().d(M(637.343, 13.888), L(386.657, 816.101))
      }
      .class(stringIsEmpty(`class`) ? "code-xml-icon-view" : "code-xml-icon-view \(`class`)")
      .style { width(iconSize) }
      .viewBox(0, 0, 1024, 829.99)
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
