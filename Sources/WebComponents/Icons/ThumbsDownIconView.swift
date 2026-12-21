import CSSBuilder
import CSSOMBuilder
import DOMBuilder
import EmbeddedSwiftUtilities
import HTMLBuilder
import SVGBuilder
import WebTypes

/// Lucide's `thumbs-down` (ISC; THIRD_PARTY_NOTICES.md): Reject: a revision's
/// verdict against it; an action button's verb mark. Lucide's own geometry
/// (lucide-static 1.60.0), carried flat into the house box: the long edge 1024,
/// the house stroke (`iconStrokeWidth`), round caps and joins, tight to the box
/// (user, 2026-10-26). SERVER + CLIENT: client code renders it too.
public struct ThumbsDownIconView: HTMLContent {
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
        M(364.45, 796.86), L(411, 605.09), L(139.64, 605.09), A(93.09, 93.09, 0, 0, 1, 50.27, 485.93),
        L(158.72, 113.57), A(93.09, 93.09, 0, 0, 1, 248.09, 46.55), L(876.45, 46.55),
        A(93.09, 93.09, 0, 0, 1, 969.54, 139.64), L(969.54, 512),
        A(93.09, 93.09, 0, 0, 1, 876.45, 605.09), L(747.99, 605.09),
        A(93.09, 93.09, 0, 0, 0, 664.67, 656.76), L(504.09, 977.45),
        A(145.69, 145.69, 0, 0, 1, 364.45, 796.86), Z())
      path().d(M(736.81, 605.09), L(736.81, 46.55))
    }
    .class(stringIsEmpty(`class`) ? "thumbs-down-icon-view" : "thumbs-down-icon-view \(`class`)")
    .style { height(iconSize) }
    .viewBox(0, 0, 1016.09, 1024)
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

#if CLIENT
  import WebAPIs

  public enum ThumbsDownIconFactory {
    public static func createElement(
      size: CSS.Length,
      class: String = ""
    ) -> DOM.Element {
      let view = ThumbsDownIconView(size: size, class: `class`)
      return renderDetachedElement(view.render(), in: .span)
    }
  }
#endif
