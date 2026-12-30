import CSSBuilder
import CSSOMBuilder
import DOMBuilder
import EmbeddedSwiftUtilities
import HTMLBuilder
import SVGBuilder
import WebTypes

/// Lucide's `lightbulb` (ISC; THIRD_PARTY_NOTICES.md): Suggest: put a
/// revision forward for evaluation; an action button's verb mark (user,
/// 2026-10-30). Lucide's own geometry (lucide-static 1.60.0), carried flat
/// into the house box: the long edge 1024, the house stroke
/// (`iconStrokeWidth`), butt caps and miter joins, tight to the box (user,
/// 2026-10-26). SERVER + CLIENT: client code renders it too.
public struct LightbulbIconView: HTMLContent {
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
      path().d(M(456.32, 650.731), L(465.45, 605.09), C(474.76, 558.55, 498.04, 525.96, 535.27, 488.73), C(581.82, 446.84, 605.09, 386.33, 605.09, 325.82), A(279.27, 279.27, 0, false, false, 46.55, 325.82), C(46.55, 372.36, 55.85, 428.22, 116.36, 488.73), C(148.95, 521.31, 176.87, 558.55, 186.18, 605.09), L(195.31, 650.731))
      path().d(M(139.635, 791.27), L(511.995, 791.27))
      path().d(M(186.185, 977.45), L(465.455, 977.45))
    }
    .class(stringIsEmpty(`class`) ? "lightbulb-icon-view" : "lightbulb-icon-view \(`class`)")
    .style { height(iconSize) }
    .viewBox(0, 0, 652, 1024)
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

  public enum LightbulbIconFactory {
    public static func createElement(
      size: CSS.Length,
      class: String = ""
    ) -> DOM.Element {
      let view = LightbulbIconView(size: size, class: `class`)
      return renderDetachedElement(view.render(), in: .span)
    }
  }
#endif
