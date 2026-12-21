import CSSBuilder
import CSSOMBuilder
import DOMBuilder
import EmbeddedSwiftUtilities
import HTMLBuilder
import SVGBuilder
import WebTypes

/// Lucide's `layers` (ISC; THIRD_PARTY_NOTICES.md): a vignette: the quiet mark
/// of what is published over what came before. Lucide's own geometry
/// (lucide-static 1.60.0), carried flat into the house box: the long edge 1024,
/// the house stroke (`iconStrokeWidth`), butt caps and miter joins, tight to the box
/// (user, 2026-10-26). SERVER + CLIENT: client code renders it too.
public struct LayersIconView: HTMLContent {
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
      path().d(M(512, 52.04), L(919.92, 256), L(512, 459.96), L(104.08, 256), Z())
      path().d(M(20.82, 429.37), L(512, 674.96), L(1003.18, 429.37))
      path().d(M(20.82, 644.37), L(512, 889.96), L(1003.18, 644.37))
    }
    .class(stringIsEmpty(`class`) ? "layers-icon-view" : "layers-icon-view \(`class`)")
    .style { width(iconSize) }
    .viewBox(0, 0, 1024, 942)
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

  public enum LayersIconFactory {
    public static func createElement(
      size: CSS.Length,
      class: String = ""
    ) -> DOM.Element {
      let view = LayersIconView(size: size, class: `class`)
      return renderDetachedElement(view.render(), in: .span)
    }
  }
#endif
