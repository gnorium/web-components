import CSSBuilder
import CSSOMBuilder
import DOMBuilder
import EmbeddedSwiftUtilities
import HTMLBuilder
import SVGBuilder
import WebTypes

/// Lucide's `save` (ISC; THIRD_PARTY_NOTICES.md): Save: keep what was entered;
/// an action button's verb mark. Lucide's own geometry (lucide-static 1.60.0),
/// carried flat into the house box: the long edge 1024, the house stroke
/// (`iconStrokeWidth`), butt caps and miter joins, tight to the box (user,
/// 2026-10-26). SERVER + CLIENT: client code renders it too.
public struct SaveIconView: HTMLContent {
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
      path().d(M(677.49, 46.55), L(720.09, 47.15), L(946.42, 274.1), L(976.85, 303.91), L(977.45, 874.02), L(977.45, 977.45), L(149.98, 977.45), L(46.55, 977.45), L(46.55, 149.98), L(46.55, 46.55), Z())
      path().d(M(770.59, 977.45), L(770.59, 615.43), L(770.58, 563.72), L(305.13, 563.72), L(253.42, 563.72), L(253.41, 977.45))
      path().d(M(253.41, 46.55), L(253.41, 253.41), L(253.41, 305.13), L(713.695, 305.13))
    }
    .class(stringIsEmpty(`class`) ? "save-icon-view" : "save-icon-view \(`class`)")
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

  public enum SaveIconFactory {
    public static func createElement(
      size: CSS.Length,
      class: String = ""
    ) -> DOM.Element {
      let view = SaveIconView(size: size, class: `class`)
      return renderDetachedElement(view.render(), in: .span)
    }
  }
#endif
