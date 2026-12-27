import CSSBuilder
import CSSOMBuilder
import DOMBuilder
import EmbeddedSwiftUtilities
import HTMLBuilder
import SVGBuilder
import WebTypes

/// Lucide's `feather` (ISC; THIRD_PARTY_NOTICES.md): Revise: write the entry
/// over again; an action button's verb mark. Lucide's own geometry
/// (lucide-static 1.60.0), carried flat into the house box: the long edge 1024,
/// the house stroke (`iconStrokeWidth`), butt caps and miter joins, tight to the box
/// (user, 2026-10-26). SERVER + CLIENT: client code renders it too.
public struct FeatherIconView: HTMLContent {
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
      path().d(M(603.61, 821.26), A(94.34, 94.34, 0, false, true, 536.82, 849), L(175, 849), L(175, 487.09), A(94.34, 94.34, 0, false, true, 202.65, 420.39), L(493.42, 129.61), A(283.03, 283.03, 0, true, true, 893.91, 530.11), Z())
      path().d(M(693.9, 330.1), L(33.5, 990.5))
      path().d(M(764.09, 660.3), L(363.7, 660.3))
    }
    .class(stringIsEmpty(`class`) ? "feather-icon-view" : "feather-icon-view \(`class`)")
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

#if CLIENT
  import WebAPIs

  public enum FeatherIconFactory {
    public static func createElement(
      size: CSS.Length,
      class: String = ""
    ) -> DOM.Element {
      let view = FeatherIconView(size: size, class: `class`)
      return renderDetachedElement(view.render(), in: .span)
    }
  }
#endif
