import CSSBuilder
import CSSOMBuilder
import DesignTokens
import DOMBuilder
import EmbeddedSwiftUtilities
import HTMLBuilder
import SVGBuilder
import WebTypes

/// Lucide's `external-link` (ISC; THIRD_PARTY_NOTICES.md): Lucide's
/// `external-link` (ISC; THIRD_PARTY_NOTICES.md). Lucide's own geometry
/// (lucide-static 1.60.0), carried flat into the house box: the long edge
/// 1024, the house stroke (`iconStrokeWidth`), butt caps and miter joins, tight to
/// the box (user, 2026-10-26). Available on SERVER + CLIENT for
/// IdentifierLinkView, which a form's rows are built with in both.
public struct ExternalLinkIconView: HTMLContent {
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
      path().d(M(620.605, 46.55), L(977.45, 46.55), L(977.45, 403.395))
      path().d(M(375.658, 648.342), L(977.45, 46.55))
      path().d(M(822.3, 517.175), L(822.3, 874.02), L(822.3, 977.45), L(149.98, 977.45), L(46.55, 977.45), L(46.55, 305.13), L(46.55, 201.7), L(506.825, 201.7))
    }
    .class(stringIsEmpty(`class`) ? "external-link-icon-view" : "external-link-icon-view \(`class`)")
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
