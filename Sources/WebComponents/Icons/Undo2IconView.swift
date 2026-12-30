import CSSBuilder
import CSSOMBuilder
import DOMBuilder
import EmbeddedSwiftUtilities
import HTMLBuilder
import SVGBuilder
import WebTypes

/// Lucide's `undo-2` (ISC; THIRD_PARTY_NOTICES.md): Revert: undo an accepted
/// revision; an action button's verb mark. Lucide's own geometry (lucide-static
/// 1.60.0), carried flat into the house box: the long edge 1024, the house
/// stroke (`iconStrokeWidth`), butt caps and miter joins, tight to the box (user,
/// 2026-10-26). SERVER + CLIENT: client code renders it too.
public struct Undo2IconView: HTMLContent {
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
      path().d(M(383.892, 668.072), L(66.32, 350.49), L(383.892, 32.917))
      path().d(M(66.32, 350.49), L(664.11, 350.49), A(313.13, 313.13, 0, false, true, 977.25, 663.62), A(313.13, 313.13, 0, false, true, 664.11, 976.76), L(418.305, 976.76))
    }
    .class(stringIsEmpty(`class`) ? "undo-2-icon-view" : "undo-2-icon-view \(`class`)")
    .style { width(iconSize) }
    .viewBox(0, 0, 1024, 1023.31)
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

  public enum Undo2IconFactory {
    public static func createElement(
      size: CSS.Length,
      class: String = ""
    ) -> DOM.Element {
      let view = Undo2IconView(size: size, class: `class`)
      return renderDetachedElement(view.render(), in: .span)
    }
  }
#endif
