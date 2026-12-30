import CSSBuilder
import CSSOMBuilder
import DOMBuilder
import EmbeddedSwiftUtilities
import HTMLBuilder
import SVGBuilder
import WebTypes

/// Lucide's `octagon-alert` (ISC; THIRD_PARTY_NOTICES.md): an error: a red
/// alert, a field's error, a failed or nullified status mark. Lucide's own
/// geometry (lucide-static 1.60.0), carried flat into the house box: the long
/// edge 1024, the house stroke (`iconStrokeWidth`), butt caps and miter joins, tight
/// to the box (user, 2026-10-26). SERVER + CLIENT: client code renders it too.
public struct OctagonAlertIconView: HTMLContent {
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
      path().d(M(465.69, 698.18), H(558.78))
      path().d(M(512, 279.275), L(512, 558.545))
      path().d(M(666.16, 46.55), L(704.71, 46.56), L(950.18, 292.03), L(977.44, 319.29), L(977.45, 666.16), L(977.44, 704.71), L(731.97, 950.18), L(704.71, 977.44), L(357.84, 977.45), L(319.29, 977.44), L(73.82, 731.97), L(46.56, 704.71), L(46.55, 357.84), L(46.56, 319.29), L(292.03, 73.82), L(319.29, 46.56), Z())
    }
    .class(stringIsEmpty(`class`) ? "octagon-alert-icon-view" : "octagon-alert-icon-view \(`class`)")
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

  public enum OctagonAlertIconFactory {
    public static func createElement(
      size: CSS.Length,
      class: String = ""
    ) -> DOM.Element {
      let view = OctagonAlertIconView(size: size, class: `class`)
      return renderDetachedElement(view.render(), in: .span)
    }
  }
#endif
