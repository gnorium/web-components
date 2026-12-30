import CSSBuilder
import CSSOMBuilder
import DOMBuilder
import EmbeddedSwiftUtilities
import HTMLBuilder
import SVGBuilder
import WebTypes

/// The Markdown mark (`M↓` in a rectangle), adapted from Dustin Curtis
/// (dcurtis/markdown-mark, CC0; credited in THIRD_PARTY_NOTICES.md) as the Raw
/// switch of a Markdown source (user, 2026-10-12). Adapted into the house
/// box: the long edge 1024, the house stroke (`iconStrokeWidth`), sharp butt
/// caps and miter joins, tight to the box with the `M` peaks kept clear of the
/// top frame border. SERVER + CLIENT: a streamed or replayed continuation
/// prompt carries it too, so its paths are written out (no number formatting on
/// the client).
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
      path().d(M(46.55, 46.55), L(977.45, 46.55), L(977.45, 601.33), L(46.55, 601.33), Z())
      path().d(M(215.65, 478.79), L(215.65, 280.28), L(349.65, 412.28), L(483.65, 280.28), L(483.65, 478.79))
      path().d(M(729.91, 169.1), L(729.91, 412.97), M(604.908, 287.968), L(729.91, 412.97), L(854.912, 287.968))
    }
    .class(stringIsEmpty(`class`) ? "markdown-icon-view" : "markdown-icon-view \(`class`)")
    .style { width(iconSize) }
    .viewBox(0, 0, 1024, 648)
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
