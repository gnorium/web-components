import CSSBuilder
import CSSOMBuilder
import DOMBuilder
import EmbeddedSwiftUtilities
import HTMLBuilder
import SVGBuilder
import WebTypes

/// Lucide's `user-plus` (ISC; THIRD_PARTY_NOTICES.md): Register: add a person;
/// an action button's verb mark. Lucide's own geometry (lucide-static 1.60.0),
/// carried flat into the house box: the long edge 1024, the house stroke
/// (`iconStrokeWidth`), butt caps and miter joins, tight to the box (user,
/// 2026-10-26). SERVER + CLIENT: client code renders it too.
public struct UserPlusIconView: HTMLContent {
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
      path().d(M(698.183, 930.896), L(698.183, 791.267), A(186.178, 186.178, 0, false, false, 512.005, 605.089), L(232.733, 605.089), A(186.178, 186.178, 0, false, false, 46.555, 791.267), L(46.555, 930.896))
      circle().cx(372.359).cy(232.733).r(186.178)
      path().d(M(837.819, 232.721), L(837.819, 605.092))
      path().d(M(1023.99, 418.911), L(651.638, 418.911))
    }
    .class(stringIsEmpty(`class`) ? "user-plus-icon-view" : "user-plus-icon-view \(`class`)")
    .style { width(iconSize) }
    .viewBox(0, 0, 1024, 930.92)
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

  public enum UserPlusIconFactory {
    public static func createElement(
      size: CSS.Length,
      class: String = ""
    ) -> DOM.Element {
      let view = UserPlusIconView(size: size, class: `class`)
      return renderDetachedElement(view.render(), in: .span)
    }
  }
#endif
