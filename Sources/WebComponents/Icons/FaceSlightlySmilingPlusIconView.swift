#if SERVER
  import CSSBuilder
  import DOMBuilder
  import EmbeddedSwiftUtilities
  import HTMLBuilder
  import SVGBuilder
  import WebTypes

  /// Lucide's `face-slightly-smiling-plus` (ISC; THIRD_PARTY_NOTICES.md):
  /// Lucide's `face-slightly-smiling-plus` (ISC; THIRD_PARTY_NOTICES.md),
  /// formerly `smile-plus`, for adding a reaction. Lucide's own geometry
  /// (lucide-static 1.60.0), carried flat into the house box: the long edge
  /// 1024, the house stroke (`iconStrokeWidth`), butt caps and miter joins, tight to
  /// the box (user, 2026-10-26).
  public struct FaceSlightlySmilingPlusIconView: HTMLContent {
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
        path().d(M(570.95, 50.29), A(465.45, 465.45, 0, true, false, 973.71, 453.05))
        path().d(M(651.61, 442.20), L(651.61, 349.11))
        path().d(M(698.16, 186.21), L(977.43, 186.21))
        path().d(M(720.13, 651.66), A(279.27, 279.27, 0, false, true, 303.87, 651.66))
        path().d(M(837.79, 46.57), L(837.79, 325.84))
        path().d(M(372.34, 442.20), L(372.34, 349.11))
      }
      .class(stringIsEmpty(`class`) ? "face-slightly-smiling-plus-icon-view" : "face-slightly-smiling-plus-icon-view \(`class`)")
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
#endif
