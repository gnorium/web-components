import CSSBuilder
import CSSOMBuilder
import DOMBuilder
import EmbeddedSwiftUtilities
import HTMLBuilder
import SVGBuilder
import WebTypes

/// Lucide's `house` (ISC; THIRD_PARTY_NOTICES.md): Home: the way back to the
/// site's front page; a link button's mark. Lucide's own geometry
/// (lucide-static 1.60.0), carried flat into the house box: the long edge 1024,
/// the house stroke (`iconStrokeWidth`), round caps and joins, tight to the box
/// (user, 2026-10-26). SERVER + CLIENT: client code renders it too.
public struct HouseIconView: HTMLContent {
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
        M(634.47, 977.45), L(634.47, 585.5), A(48.99, 48.99, 0, 0, 0, 585.48, 536.51), L(389.5, 536.51),
        A(48.99, 48.99, 0, 0, 0, 340.51, 585.5), L(340.51, 977.45))
      path().d(
        M(46.55, 438.52), A(97.99, 97.99, 0, 0, 1, 81.28, 363.66), L(424.24, 69.69),
        A(97.99, 97.99, 0, 0, 1, 550.74, 69.69), L(893.7, 363.66),
        A(97.99, 97.99, 0, 0, 1, 928.44, 438.52), L(928.44, 879.47),
        A(97.99, 97.99, 0, 0, 1, 830.45, 977.45), L(144.53, 977.45),
        A(97.99, 97.99, 0, 0, 1, 46.55, 879.47), Z())
    }
    .class(stringIsEmpty(`class`) ? "house-icon-view" : "house-icon-view \(`class`)")
    .style { height(iconSize) }
    .viewBox(0, 0, 974.98, 1024)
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

  public enum HouseIconFactory {
    public static func createElement(
      size: CSS.Length,
      class: String = ""
    ) -> DOM.Element {
      let view = HouseIconView(size: size, class: `class`)
      return renderDetachedElement(view.render(), in: .span)
    }
  }
#endif
