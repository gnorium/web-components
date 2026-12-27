import CSSBuilder
import CSSOMBuilder
import DOMBuilder
import EmbeddedSwiftUtilities
import HTMLBuilder
import SVGBuilder
import WebTypes

/// Lucide's `gavel` (ISC; THIRD_PARTY_NOTICES.md): formerly the committed
/// mark (replaced by `SignatureIconView`); currently unused. Lucide's own geometry
/// (lucide-static 1.60.0), carried flat into the house box: the long edge 1024,
/// the house stroke (`iconStrokeWidth`), butt caps and miter joins, tight to the box
/// (user, 2026-10-26). SERVER + CLIENT: client code renders it too.
public struct GavelIconView: HTMLContent {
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
      path().d(M(613.03, 552.51), L(217.58, 947.92), A(47.18, 47.18, 0, false, true, 75.98, 806.37), L(471.58, 410.92))
      path().d(M(707.41, 694.07), L(990.5, 410.97))
      path().d(M(966.92, 434.56), L(589.44, 57.08))
      path().d(M(329.93, 316.59), L(613.03, 33.5))
      path().d(M(353.52, 293), L(731, 670.48))
    }
    .class(stringIsEmpty(`class`) ? "gavel-icon-view" : "gavel-icon-view \(`class`)")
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

  public enum GavelIconFactory {
    public static func createElement(
      size: CSS.Length,
      class: String = ""
    ) -> DOM.Element {
      let view = GavelIconView(size: size, class: `class`)
      return renderDetachedElement(view.render(), in: .span)
    }
  }
#endif
