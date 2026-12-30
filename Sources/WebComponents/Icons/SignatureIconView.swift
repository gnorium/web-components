import CSSBuilder
import CSSOMBuilder
import DOMBuilder
import EmbeddedSwiftUtilities
import HTMLBuilder
import SVGBuilder
import WebTypes

/// Lucide's `signature` (ISC; THIRD_PARTY_NOTICES.md): Commit: an admin's name
/// put to what is sent on to its process; an action button's verb mark (user,
/// 2026-11-13: the gavel read as a verdict, which a Commit is not). Lucide's
/// own geometry (lucide-static 1.60.0), carried flat into the house box: the
/// long edge 1024, the house stroke (`iconStrokeWidth`), butt caps and miter joins,
/// tight to the box (user, 2026-10-26). SERVER + CLIENT: client code renders it
/// too.
public struct SignatureIconView: HTMLContent {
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
      path().d(M(963.699, 811.937), L(822.87, 689.93), A(24.5, 24.5, 0, false, false, 781.52, 707.96), L(781.52, 732.46), A(49, 49, 0, false, true, 732.52, 781.46), L(634.53, 781.46), A(49, 49, 0, false, true, 585.53, 732.46), C(585.53, 607.76, 389.97, 537.94, 169.04, 536.47), A(48.99, 48.99, 0, false, false, 169.04, 781.46), C(372.53, 781.46, 401.54, 228.03, 448.72, 119.91), A(122.5, 122.5, 0, true, true, 610.91, 280.89), L(568.415, 299.879))
      path().d(M(0.005, 977.45), L(975.065, 977.45))
    }
    .class(stringIsEmpty(`class`) ? "signature-icon-view" : "signature-icon-view \(`class`)")
    .style { height(iconSize) }
    .viewBox(0, 0, 994.18, 1024)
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

  public enum SignatureIconFactory {
    public static func createElement(
      size: CSS.Length,
      class: String = ""
    ) -> DOM.Element {
      let view = SignatureIconView(size: size, class: `class`)
      return renderDetachedElement(view.render(), in: .span)
    }
  }
#endif
