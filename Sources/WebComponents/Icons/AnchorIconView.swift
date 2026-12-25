import CSSBuilder
import CSSOMBuilder
import DOMBuilder
import EmbeddedSwiftUtilities
import HTMLBuilder
import SVGBuilder
import WebTypes

/// Lucide's `anchor` (ISC; THIRD_PARTY_NOTICES.md): in-page anchor jumps to
/// related thread acts behind the quiet footer trigger beside ⓘ. Lucide's own
/// geometry (lucide-static 1.60.0), carried flat into the house box: the long
/// edge 1024, the house stroke (`iconStrokeWidth`), butt caps and miter joins,
/// tight to the box (user, 2026-10-26). SERVER + CLIENT: client code renders
/// it too.
public struct AnchorIconView: HTMLContent {
  let iconSize: CSS.Length
  let `class`: String

  public init(size: CSS.Length, class: String = "") {
    self.iconSize = size
    self.class = `class`
  }

  public func build() -> DOM.Node {
    svg {
      path().d(M(512, 977.45), L(512, 325.82))
      path().d(M(186.18, 512), H(46.55), A(465.45, 465.45, 0, 0, 0, 977.45, 512), H(837.82))
      circle().cx(512).cy(186.18).r(139.64)
    }
    .class(stringIsEmpty(`class`) ? "anchor-icon-view" : stringJoin(["anchor-icon-view", `class`], separator: " "))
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
