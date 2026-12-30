import CSSBuilder
import CSSOMBuilder
import DesignTokens
import DOMBuilder
import EmbeddedSwiftUtilities
import HTMLBuilder
import SVGBuilder
import WebTypes

/// Lucide's `copy` (ISC; THIRD_PARTY_NOTICES.md): Overlapping-rectangles copy
/// glyph. Lucide's own geometry (lucide-static 1.60.0), carried flat into the
/// house box: the long edge 1024, the house stroke (`iconStrokeWidth`), round
/// caps and joins, tight to the box (user, 2026-10-26). Available on SERVER +
/// CLIENT for CopyIconFactory.
public struct CopyIconView: HTMLContent {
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
      rect().x(325.82).y(325.82).width(651.63).height(651.63)
      path().d(M(186.185, 698.18), L(139.64, 698.18), C(88.44, 698.18, 46.55, 656.29, 46.55, 605.09), L(46.55, 139.64), C(46.55, 88.44, 88.44, 46.55, 139.64, 46.55), L(605.09, 46.55), C(656.29, 46.55, 698.18, 88.44, 698.18, 139.64), L(698.18, 186.185))
    }
    .class(stringIsEmpty(`class`) ? "copy-icon-view" : "copy-icon-view \(`class`)")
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

  public enum CopyIconFactory {
    public static func createElement(
      size: CSS.Length,
      class: String = ""
    ) -> DOM.Element {
      let view = CopyIconView(size: size, class: `class`)
      return renderDetachedElement(view.render(), in: .span)
    }
  }
#endif
