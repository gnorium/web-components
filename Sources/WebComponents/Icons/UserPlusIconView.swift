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
      path().d(M(730.33, 925.7), L(730.33, 828.1), A(195.21, 195.21, 0, false, false, 535.12, 632.89), L(242.3, 632.89), A(195.21, 195.21, 0, false, false, 47.09, 828.1), L(47.09, 925.7))
      circle().cx(388.7).cy(242.47).r(195.21)
      path().d(M(876.74, 291.26), L(876.74, 584.09))
      path().d(M(1023.14, 437.68), L(730.33, 437.68))
    }
    .class(stringIsEmpty(`class`) ? "user-plus-icon-view" : "user-plus-icon-view \(`class`)")
    .style { width(iconSize) }
    .viewBox(0, 0, 1024, 926)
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
