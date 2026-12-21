import CSSBuilder
import CSSOMBuilder
import DOMBuilder
import EmbeddedSwiftUtilities
import HTMLBuilder
import SVGBuilder
import WebTypes

/// Lucide's `thumbs-up` (ISC; THIRD_PARTY_NOTICES.md): Accept: a revision's
/// verdict in its favor; an action button's verb mark. Lucide's own geometry
/// (lucide-static 1.60.0), carried flat into the house box: the long edge 1024,
/// the house stroke (`iconStrokeWidth`), butt caps and miter joins, tight to the box
/// (user, 2026-10-26). SERVER + CLIENT: client code renders it too.
public struct ThumbsUpIconView: HTMLContent {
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
      path().d(M(651.64, 228.14), L(605.09, 419.91), L(876.45, 419.91), A(93.09, 93.09, 0, 0, 1, 965.82, 539.07), L(857.37, 911.43), A(93.09, 93.09, 0, 0, 1, 768, 978.45), L(139.64, 978.45), A(93.09, 93.09, 0, 0, 1, 46.55, 885.36), L(46.55, 513), A(93.09, 93.09, 0, 0, 1, 139.64, 419.91), L(268.1, 419.91), A(93.09, 93.09, 0, 0, 0, 351.42, 368.24), L(512, 47.55), A(145.69, 145.69, 0, 0, 1, 651.64, 228.14), Z())
      path().d(M(279.27, 419.91), L(279.27, 978.45))
    }
    .class(stringIsEmpty(`class`) ? "thumbs-up-icon-view" : "thumbs-up-icon-view \(`class`)")
    .style { height(iconSize) }
    .viewBox(0, 0, 1017, 1024)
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

  public enum ThumbsUpIconFactory {
    public static func createElement(
      size: CSS.Length,
      class: String = ""
    ) -> DOM.Element {
      let view = ThumbsUpIconView(size: size, class: `class`)
      return renderDetachedElement(view.render(), in: .span)
    }
  }
#endif
