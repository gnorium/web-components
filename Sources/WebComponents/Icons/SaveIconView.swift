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
/// (`iconStrokeWidth`), round caps and joins, tight to the box (user,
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
      path().d(
        M(677.49, 46.55), A(103.43, 103.43, 0, 0, 1, 749.9, 77.58), L(946.42, 274.1),
        A(103.43, 103.43, 0, 0, 1, 977.45, 346.51), L(977.45, 874.02),
        A(103.43, 103.43, 0, 0, 1, 874.02, 977.45), L(149.98, 977.45),
        A(103.43, 103.43, 0, 0, 1, 46.55, 874.02), L(46.55, 149.98),
        A(103.43, 103.43, 0, 0, 1, 149.98, 46.55), Z())
      path().d(
        M(770.59, 977.45), L(770.59, 615.43), A(51.72, 51.72, 0, 0, 0, 718.87, 563.72),
        L(305.13, 563.72), A(51.72, 51.72, 0, 0, 0, 253.41, 615.43), L(253.41, 977.45))
      path().d(
        M(253.41, 46.55), L(253.41, 253.41), A(51.72, 51.72, 0, 0, 0, 305.13, 305.13), L(667.15, 305.13))
    }
    .class(stringIsEmpty(`class`) ? "save-icon-view" : "save-icon-view \(`class`)")
    .style { height(iconSize) }
    .viewBox(0, 0, 1024, 1024)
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
