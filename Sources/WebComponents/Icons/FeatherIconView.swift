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
      path().d(M(616.481, 794.703), A(91.119, 91.119, 0, false, true, 551.971, 821.496), L(202.504, 821.496), L(202.504, 471.942), A(91.119, 91.119, 0, false, true, 229.21, 407.519), L(510.053, 126.666), A(273.367, 273.367, 0, true, true, 896.87, 513.493), Z())
      path().d(M(736.601, 287.399), L(32.922, 991.078))
      path().d(M(771.482, 639.238), L(384.762, 639.238))
    }
    .class(stringIsEmpty(`class`) ? "feather-icon-view" : "feather-icon-view \(`class`)")
    .style { height(iconSize) }
    .viewBox(0, 0, 1023.56, 1024)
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
