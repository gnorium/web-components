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
/// the house stroke (`iconStrokeWidth`), round caps and joins, tight to the box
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
      path().d(
        M(550.22, 54.93), A(93.01, 93.01, 0, 0, 0, 473.01, 54.93), L(74.45, 236.31),
        A(46.51, 46.51, 0, 0, 0, 74.45, 321.42), L(473.48, 503.26),
        A(93.01, 93.01, 0, 0, 0, 550.68, 503.26), L(949.71, 321.88),
        A(46.51, 46.51, 0, 0, 0, 949.71, 236.78), Z())
      path().d(
        M(46.55, 511.63), A(46.51, 46.51, 0, 0, 0, 73.52, 553.95), L(473.48, 735.8),
        A(93.01, 93.01, 0, 0, 0, 550.22, 735.8), L(949.25, 554.42),
        A(46.51, 46.51, 0, 0, 0, 976.69, 511.63))
      path().d(
        M(46.55, 744.17), A(46.51, 46.51, 0, 0, 0, 73.52, 786.49), L(473.48, 968.33),
        A(93.01, 93.01, 0, 0, 0, 550.22, 968.33), L(949.25, 786.95),
        A(46.51, 46.51, 0, 0, 0, 976.69, 744.17))
    }
    .class(stringIsEmpty(`class`) ? "layers-icon-view" : "layers-icon-view \(`class`)")
    .style { width(iconSize) }
    .viewBox(0, 0, 1024, 1023.16)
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
