#if SERVER
  import CSSBuilder
  import CSSOMBuilder
  import DesignTokens
  import DOMBuilder
  import EmbeddedSwiftUtilities
  import HTMLBuilder
  import SVGBuilder
  import WebTypes

  /// Lucide's `message-circle-question-mark` (ISC; THIRD_PARTY_NOTICES.md):
  /// Lucide's `message-circle-question-mark` (ISC; THIRD_PARTY_NOTICES.md).
  /// Lucide's own geometry (lucide-static 1.60.0), carried flat into the house
  /// box: the long edge 1024, the house stroke (`iconStrokeWidth`), round caps
  /// and joins, tight to the box (user, 2026-10-26).
  public struct MessageCircleQuestionMarkIconView: HTMLContent {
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
        path().d(M(92.72, 714.08), A(93.09, 93.09, 0, false, true, 97.08, 768.4), L(47.51, 921.53), A(46.55, 46.55, 0, false, false, 105.04, 975.88), L(263.9, 929.45), A(93.09, 93.09, 0, false, true, 315.05, 933.73), A(465.4, 465.4, 0, true, false, 92.72, 714.08))
        path().d(M(361.078, 416.252), L(376.54, 372.35), A(139.64, 139.64, 0, false, true, 647.89, 418.89), C(647.89, 511.98, 508.26, 558.53, 508.26, 558.53), L(464.104, 573.251))
        path().d(M(465.67, 744.71), H(558.76))
      }
      .class(stringIsEmpty(`class`) ? "message-circle-question-mark-icon-view" : "message-circle-question-mark-icon-view \(`class`)")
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
