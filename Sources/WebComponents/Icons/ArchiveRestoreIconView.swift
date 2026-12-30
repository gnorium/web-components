import CSSBuilder
import CSSOMBuilder
import DOMBuilder
import EmbeddedSwiftUtilities
import HTMLBuilder
import SVGBuilder
import WebTypes

/// Lucide's `archive-restore` (ISC; THIRD_PARTY_NOTICES.md): Recover: take a
/// discarded object back; an action button's verb mark. Lucide's own geometry
/// (lucide-static 1.60.0), carried flat into the house box: the long edge 1024,
/// the house stroke (`iconStrokeWidth`), butt caps and miter joins, tight to the box
/// (user, 2026-10-26). SERVER + CLIENT: client code renders it too.
public struct ArchiveRestoreIconView: HTMLContent {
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
      rect().x(46.55).y(46.55).width(930.9).height(232.73)
      path().d(M(139.64, 279.27), L(139.64, 791.27), L(139.64, 884.36), L(372.365, 884.36))
      path().d(M(884.36, 279.27), L(884.36, 791.27), L(884.36, 884.36), L(651.635, 884.36))
      path().d(M(339.448, 638.002), L(512, 465.45), L(684.552, 638.002))
      path().d(M(512, 465.45), L(512, 930.905))
    }
    .class(stringIsEmpty(`class`) ? "archive-restore-icon-view" : "archive-restore-icon-view \(`class`)")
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

  public enum ArchiveRestoreIconFactory {
    public static func createElement(
      size: CSS.Length,
      class: String = ""
    ) -> DOM.Element {
      let view = ArchiveRestoreIconView(size: size, class: `class`)
      return renderDetachedElement(view.render(), in: .span)
    }
  }
#endif
