import CSSBuilder
import CSSOMBuilder
import DOMBuilder
import EmbeddedSwiftUtilities
import HTMLBuilder
import SVGBuilder
import WebTypes

/// Lucide's `braces` (ISC; THIRD_PARTY_NOTICES.md): Lucide's `braces` (`{}`)
/// (ISC; THIRD_PARTY_NOTICES.md), the JSON switch of a tool call. Lucide's own
/// geometry (lucide-static 1.60.0), carried flat into the house box: the long
/// edge 1024, the house stroke (`iconStrokeWidth`), butt caps and miter joins, tight
/// to the box (user, 2026-10-26). SERVER + CLIENT: a streamed or replayed tool
/// card carries it too.
public struct BracesIconView: HTMLContent {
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
      path().d(M(305.675, 46.55), L(207.41, 46.55), A(103.43, 103.43, 0, false, false, 103.98, 149.98), L(103.98, 408.57), A(103.43, 103.43, 0, false, true, 0.55, 512), A(103.43, 103.43, 0, false, true, 103.98, 615.43), L(103.98, 874.02), C(103.98, 930.91, 150.53, 977.45, 207.41, 977.45), L(305.675, 977.45))
      path().d(M(626.325, 977.45), L(724.59, 977.45), A(103.43, 103.43, 0, false, false, 828.02, 874.02), L(828.02, 615.43), C(828.02, 558.55, 874.57, 512, 931.45, 512), A(103.43, 103.43, 0, false, true, 828.02, 408.57), L(828.02, 149.98), A(103.43, 103.43, 0, false, false, 724.59, 46.55), L(626.325, 46.55))
    }
    .class(stringIsEmpty(`class`) ? "braces-icon-view" : "braces-icon-view \(`class`)")
    .style { height(iconSize) }
    .viewBox(0, 0, 932, 1024)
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
