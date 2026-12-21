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
        path().d(M(779.51, 549.7), L(957.85, 371.36), L(779.51, 193.02))
        path().d(M(244.49, 193.02), L(66.15, 371.36), L(244.49, 549.7))
        path().d(M(623.46, 14.68), L(400.54, 728.04))
      }
      .class(stringIsEmpty(`class`) ? "code-xml-icon-view" : "code-xml-icon-view \(`class`)")
      .style { width(iconSize) }
      .viewBox(0, 0, 1024, 742)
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
