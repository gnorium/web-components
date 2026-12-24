import CSSBuilder
import CSSOMBuilder
import DOMBuilder
import EmbeddedSwiftUtilities
import HTMLBuilder
import SVGBuilder
import WebTypes

/// Lucide's `scale` (ISC; THIRD_PARTY_NOTICES.md): Compare: balance scales
/// for comparing two revisions, instances, or vignettes. Lucide's own
/// geometry carried flat into the house box (1024 wide, `iconStrokeWidth`,
/// butt caps, miter joins, pan loops tucked cleanly inside the beam so no
/// acute miter spikes above the crossbar). SERVER + CLIENT.
public struct ScaleIconView: HTMLContent {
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
      path().d(M(512, 0), V(884.36))
      path().d(M(279.27, 884.36), H(744.73))
      path().d(
        M(93.09, 232.73), H(186.19),
        C(279.27, 232.73, 418.91, 186.18, 512, 139.63),
        C(605.09, 186.18, 744.73, 232.73, 837.82, 232.73),
        H(930.9))
      path().d(
        M(186.19, 249.02), L(50.27, 651.63),
        C(89.69, 681.88, 137.26, 698.18, 186.19, 698.18),
        C(235.11, 698.18, 282.68, 681.88, 322.1, 651.63),
        L(186.19, 249.02))
      path().d(
        M(837.82, 249.02), L(701.9, 651.63),
        C(741.32, 681.88, 788.89, 698.18, 837.82, 698.18),
        C(886.74, 698.18, 934.31, 681.88, 973.73, 651.63),
        L(837.82, 249.02))
    }
    .class(stringIsEmpty(`class`) ? "scale-icon-view" : "scale-icon-view \(`class`)")
    .style { width(iconSize) }
    .viewBox(0, 0, 1024, 931)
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

  public enum ScaleIconFactory {
    public static func createElement(
      size: CSS.Length,
      class: String = ""
    ) -> DOM.Element {
      let view = ScaleIconView(size: size, class: `class`)
      return renderDetachedElement(view.render(), in: .span)
    }
  }
#endif
