import CSSBuilder
import CSSOMBuilder
import DOMBuilder
import EmbeddedSwiftUtilities
import HTMLBuilder
import SVGBuilder
import WebTypes

/// Lucide's `code` (`<>`, ISC; THIRD_PARTY_NOTICES.md), the Raw switch for a
/// Computorium session's wire chat template—distinct from `CodeXMLIconView`
/// (`</>`) for TEI XML, `BracesIconView` (`{}`) for JSON, and `MarkdownIconView`
/// for Markdown. Carried flat into the house box: the long edge 1024, the house
/// stroke (`iconStrokeWidth`), sharp butt caps and miter joins, tight to the
/// box. SERVER + CLIENT: client code renders it too.
public struct CodeIconView: HTMLContent {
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
      path().d(M(690.47, 568.32), L(958.18, 300.62), L(690.47, 32.91))
      path().d(M(333.53, 32.91), L(65.82, 300.62), L(333.53, 568.32))
    }
    .class(stringIsEmpty(`class`) ? "code-icon-view" : "code-icon-view \(`class`)")
    .style { width(iconSize) }
    .viewBox(0, 0, 1024, 601.24)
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
