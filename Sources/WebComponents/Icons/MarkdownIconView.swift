import CSSBuilder
import CSSOMBuilder
import DOMBuilder
import EmbeddedSwiftUtilities
import HTMLBuilder
import SVGBuilder
import WebTypes

/// The Markdown mark (`M↓` in a rounded rectangle) by Dustin Curtis
/// (dcurtis/markdown-mark, CC0; credited in THIRD_PARTY_NOTICES.md), the Raw
/// switch of a Markdown source (user, 2026-10-12). Carried flat into the house
/// box: the long edge 1024, the house stroke (`iconStrokeWidth`), round caps
/// and joins, tight to the box (user, 2026-10-26). SERVER + CLIENT: a streamed
/// or replayed continuation prompt carries it too, so its paths are written out
/// (no number formatting on the client).
public struct MarkdownIconView: HTMLContent {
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
      path().d(
        M(112.37, 46.55), L(911.63, 46.55), A(65.82, 65.82, 0, 0, 1, 977.45, 112.37), L(977.45, 535.51),
        A(65.82, 65.82, 0, 0, 1, 911.63, 601.33), L(112.37, 601.33),
        A(65.82, 65.82, 0, 0, 1, 46.55, 535.51), L(46.55, 112.37),
        A(65.82, 65.82, 0, 0, 1, 112.37, 46.55), Z())
      path().d(M(211.1, 441.48), L(211.1, 206.4), L(352.15, 349.8), L(493.19, 206.4), L(493.19, 441.48))
      path().d(M(751.78, 206.4), L(751.78, 441.48), M(638.94, 328.64), L(751.78, 441.48), L(864.62, 328.64))
    }
    .class(stringIsEmpty(`class`) ? "markdown-icon-view" : "markdown-icon-view \(`class`)")
    .style { width(iconSize) }
    .viewBox(0, 0, 1024, 647.88)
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
