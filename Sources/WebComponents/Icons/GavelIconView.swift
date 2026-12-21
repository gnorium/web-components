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
/// the house stroke (`iconStrokeWidth`), round caps and joins, tight to the box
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
      path().d(
        M(605.15, 558.46), L(215.11, 948.45), A(46.53, 46.53, 0, 0, 1, 75.45, 808.84), L(465.63, 418.8))
      path().d(M(698.23, 698.08), L(977.45, 418.85))
      path().d(M(954.19, 442.12), L(581.88, 69.81))
      path().d(M(325.92, 325.77), L(605.15, 46.55))
      path().d(M(349.19, 302.5), L(721.5, 674.81))
    }
    .class(stringIsEmpty(`class`) ? "gavel-icon-view" : "gavel-icon-view \(`class`)")
    .style { width(iconSize) }
    .viewBox(0, 0, 1024, 1023.93)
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
