import CSSBuilder
import CSSOMBuilder
import DOMBuilder
import EmbeddedSwiftUtilities
import HTMLBuilder
import SVGBuilder
import WebTypes

/// Lucide's `bookmark-check` (ISC; THIRD_PARTY_NOTICES.md): ported, not yet
/// placed. Lucide's own geometry (lucide-static 1.60.0), carried flat into the
/// house box: the long edge 1024, the house stroke (`iconStrokeWidth`), round
/// caps and joins, tight to the box (user, 2026-10-26). SERVER + CLIENT: client
/// code renders it too.
public struct BookmarkCheckIconView: HTMLContent {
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
      path().d(M(621.62, 47.45), L(717.33, 47.45), L(717.34, 861.02), L(717.3, 943.43), L(429.81, 779.19), L(382.33, 752.07), L(118.93, 902.56), L(47.38, 943.43), L(47.34, 143.16), L(47.35, 47.46), Z())
      path().d(M(205.859, 349.526), L(334.48, 478.16), L(558.822, 253.818))
    }
    .class(stringIsEmpty(`class`) ? "bookmark-check-icon-view" : "bookmark-check-icon-view \(`class`)")
    .style { height(iconSize) }
    .viewBox(0, 0, 764, 1024)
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

#if CLIENT
  import WebAPIs

  public enum BookmarkCheckIconFactory {
    public static func createElement(
      size: CSS.Length,
      class: String = ""
    ) -> DOM.Element {
      let view = BookmarkCheckIconView(size: size, class: `class`)
      return renderDetachedElement(view.render(), in: .span)
    }
  }
#endif
