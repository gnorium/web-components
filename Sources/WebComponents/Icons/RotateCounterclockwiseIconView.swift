import CSSBuilder
import CSSOMBuilder
import DOMBuilder
import EmbeddedSwiftUtilities
import HTMLBuilder
import SVGBuilder
import WebTypes

/// Lucide's `rotate-ccw` (ISC; THIRD_PARTY_NOTICES.md): Replay: run a recorded
/// session again from its start; an action button's verb mark. Lucide's own
/// geometry (lucide-static 1.60.0), carried flat into the house box: the long
/// edge 1024, the house stroke (`iconStrokeWidth`), butt caps and miter joins, tight
/// to the box (user, 2026-10-26). SERVER + CLIENT: client code renders it too.
public struct RotateCounterclockwiseIconView: HTMLContent {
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
      path().d(M(46.55, 465.455), L(46.55, 512), A(465.45, 465.45, 0, true, false, 512, 46.55), A(504.24, 504.24, 0, false, false, 163.43, 188.25), L(46.55, 305.13))
      path().d(M(46.55, 0.005), L(46.55, 305.13), L(351.675, 305.13))
    }
    .class(stringIsEmpty(`class`) ? "rotate-counterclockwise-icon-view" : "rotate-counterclockwise-icon-view \(`class`)")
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

  public enum RotateCounterclockwiseIconFactory {
    public static func createElement(
      size: CSS.Length,
      class: String = ""
    ) -> DOM.Element {
      let view = RotateCounterclockwiseIconView(size: size, class: `class`)
      return renderDetachedElement(view.render(), in: .span)
    }
  }
#endif
