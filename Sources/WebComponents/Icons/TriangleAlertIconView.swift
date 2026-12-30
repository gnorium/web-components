import CSSBuilder
import CSSOMBuilder
import DOMBuilder
import EmbeddedSwiftUtilities
import HTMLBuilder
import SVGBuilder
import WebTypes

/// Lucide's `triangle-alert` (ISC; THIRD_PARTY_NOTICES.md): a warning: an
/// orange alert, a stale figure. Lucide's own geometry (lucide-static 1.60.0),
/// carried flat into the house box: the long edge 1024, the house stroke
/// (`iconStrokeWidth`), butt caps and miter joins, tight to the box (user,
/// 2026-10-26). SERVER + CLIENT: client code renders it too.
public struct TriangleAlertIconView: HTMLContent {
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
      path().d(M(512, 93.09), L(943.38, 840.26), L(80.62, 840.26), Z())
      path().d(M(512, 312.935), L(512, 592.065))
      path().d(M(465.45, 680), H(558.54))
    }
    .class(stringIsEmpty(`class`) ? "triangle-alert-icon-view" : "triangle-alert-icon-view \(`class`)")
    .style { width(iconSize) }
    .viewBox(0, 0, 1024, 887)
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

  public enum TriangleAlertIconFactory {
    public static func createElement(
      size: CSS.Length,
      class: String = ""
    ) -> DOM.Element {
      let view = TriangleAlertIconView(size: size, class: `class`)
      return renderDetachedElement(view.render(), in: .span)
    }
  }
#endif
