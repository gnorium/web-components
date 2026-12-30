import CSSBuilder
import CSSOMBuilder
import DOMBuilder
import EmbeddedSwiftUtilities
import HTMLBuilder
import SVGBuilder
import WebTypes

/// Lucide's `refresh-cw` (ISC; THIRD_PARTY_NOTICES.md), for sync and retry.
/// Lucide's own geometry (lucide-static 1.60.0), carried flat into the house
/// box: the long edge 1024, the house stroke (`iconStrokeWidth`), round caps
/// and joins, tight to the box (user, 2026-10-26). SERVER + CLIENT.
public struct RefreshClockwiseIconView: HTMLContent {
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
      path().d(M(46.55, 558.545), L(46.55, 512), A(465.45, 465.45, 0, false, true, 512, 46.55), A(504.24, 504.24, 0, false, true, 860.57, 188.25), L(977.45, 305.13))
      path().d(M(977.45, 0.005), L(977.45, 305.13), L(672.325, 305.13))
      path().d(M(977.45, 465.455), L(977.45, 512), A(465.45, 465.45, 0, false, true, 512, 977.45), A(504.24, 504.24, 0, false, true, 163.43, 835.75), L(46.55, 718.87))
      path().d(M(351.675, 718.87), L(46.55, 718.87), L(46.55, 1023.995))
    }
    .class(stringIsEmpty(`class`) ? "refresh-clockwise-icon-view" : "refresh-clockwise-icon-view \(`class`)")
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
