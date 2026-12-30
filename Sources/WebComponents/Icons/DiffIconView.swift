import CSSBuilder
import CSSOMBuilder
import DOMBuilder
import EmbeddedSwiftUtilities
import HTMLBuilder
import SVGBuilder
import WebTypes

/// Lucide's `diff` (ISC; THIRD_PARTY_NOTICES.md): a diff: the mark of a
/// multiline diff's label. Lucide's own geometry (lucide-static 1.60.0),
/// carried flat into the house box: the long edge 1024, the house stroke
/// (`iconStrokeWidth`), butt caps and miter joins, tight to the box (user,
/// 2026-10-26). SERVER + CLIENT: client code renders it too.
public struct DiffIconView: HTMLContent {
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
      path().d(M(408.573, 0.01), L(408.573, 817.126))
      path().d(M(0.01, 408.573), L(817.135, 408.573))
      path().d(M(0.01, 977.445), L(817.135, 977.445))
    }
    .class(stringIsEmpty(`class`) ? "diff-icon-view" : "diff-icon-view \(`class`)")
    .style { height(iconSize) }
    .viewBox(0, 0, 817.16, 1024)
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

  public enum DiffIconFactory {
    public static func createElement(
      size: CSS.Length,
      class: String = ""
    ) -> DOM.Element {
      let view = DiffIconView(size: size, class: `class`)
      return renderDetachedElement(view.render(), in: .span)
    }
  }
#endif
